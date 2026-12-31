//  Copyright © MonitorControl. @JoniVR, @theOneyouseek, @waydabber and others
//  Fork software-volume support for HDMI/DisplayPort outputs without hardware volume.

import AudioToolbox
import Cocoa
import CoreAudio
import Foundation
import os.log

/// Software volume for outputs that cannot set hardware/Core Audio volume.
/// Uses a macOS 14.2+ process tap: mute system output at the source, replay with gain.
final class SoftwareVolumeController {
  static let shared = SoftwareVolumeController()

  private let queue = DispatchQueue(label: "MonitorControl.softwareVolume")
  private var engine: SoftwareVolumeEngine?
  private var permissionAlertShown = false

  private init() {}

  var isSupported: Bool {
    if #available(macOS 14.2, *) {
      return true
    }
    return false
  }

  func refresh() {
    self.queue.async {
      self.refreshLocked()
    }
  }

  func stop() {
    self.queue.sync {
      self.stopEngineLocked()
    }
  }

  func setGain(_ gain: Float) {
    self.queue.async {
      self.engine?.setTargetGain(max(0, min(1, gain)))
    }
  }

  func displayUsesSoftwareVolume(_ display: OtherDisplay) -> Bool {
    display.softwareVolumeEnabled() && self.isSupported
  }

  func shouldControlVolume(for display: OtherDisplay) -> Bool {
    guard self.displayUsesSoftwareVolume(display), let device = AudioOutputInfo.defaultOutput(), !device.canSetVolume else {
      return false
    }
    return DisplayManager.shared.displayMatchesAudioDevice(display, deviceName: device.name) || DisplayManager.shared.getOtherDisplays().count == 1
  }

  func currentControlledDisplay() -> OtherDisplay? {
    DisplayManager.shared.getOtherDisplays().first { self.shouldControlVolume(for: $0) }
  }

  func defaultOutputCannotSetVolume() -> Bool {
    guard let device = AudioOutputInfo.defaultOutput() else {
      return false
    }
    return !device.canSetVolume
  }

  private func refreshLocked() {
    guard self.isSupported else {
      self.stopEngineLocked()
      return
    }
    if #available(macOS 14.2, *) {
      self.refreshModernLocked()
    } else {
      self.stopEngineLocked()
    }
  }

  @available(macOS 14.2, *)
  private func refreshModernLocked() {
    guard app.sleepID == 0, app.reconfigureID == 0, let display = self.currentControlledDisplay(), let device = AudioOutputInfo.defaultOutput() else {
      self.stopEngineLocked()
      return
    }
    let muted = display.readPrefAsInt(for: .audioMuteScreenBlank) == 1
    let volume = display.prefExists(for: .audioSpeakerVolume) ? display.readPrefAsFloat(for: .audioSpeakerVolume) : 1
    let gain: Float = muted ? 0 : max(0, min(1, volume))
    // Keep 100% unmuted playback bit-transparent by leaving the original path alone.
    if gain >= 0.999 {
      self.stopEngineLocked()
      return
    }
    if let engine = self.engine, engine.deviceUID == device.uid {
      engine.setTargetGain(gain)
      return
    }
    self.stopEngineLocked()
    do {
      let engine = try SoftwareVolumeEngine(deviceUID: device.uid, deviceName: device.name, initialGain: gain)
      self.engine = engine
      os_log("Software volume started for %{public}@ at gain %{public}@", type: .info, device.name, String(gain))
    } catch {
      os_log("Software volume failed: %{public}@", type: .error, error.localizedDescription)
      DispatchQueue.main.async {
        self.showPermissionAlertIfNeeded(error: error)
      }
    }
  }

  private func stopEngineLocked() {
    if self.engine != nil {
      os_log("Software volume stopped", type: .info)
    }
    self.engine?.stop()
    self.engine = nil
  }

  private func showPermissionAlertIfNeeded(error: Error) {
    guard !self.permissionAlertShown else {
      return
    }
    self.permissionAlertShown = true
    let alert = NSAlert()
    alert.messageText = NSLocalizedString("Software volume needs permission", comment: "Shown in the alert dialog")
    alert.informativeText = NSLocalizedString("MonitorControl needs System Audio Recording permission to change the volume of HDMI or DisplayPort displays that have no hardware volume control.\n\nOpen System Settings » Privacy & Security » Screen & System Audio Recording (or System Audio Recording Only) and enable MonitorControl, then try the volume keys again.\n\nIf BetterDisplay software audio is also enabled, turn one of them off.", comment: "Shown in the alert dialog") + "\n\n" + error.localizedDescription
    alert.addButton(withTitle: NSLocalizedString("Open System Settings", comment: "Shown in the alert dialog"))
    alert.addButton(withTitle: NSLocalizedString("OK", comment: "Shown in the alert dialog"))
    if alert.runModal() == .alertFirstButtonReturn, let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
      NSWorkspace.shared.open(url)
    }
  }
}

struct AudioOutputInfo {
  let id: AudioDeviceID
  let uid: String
  let name: String
  let canSetVolume: Bool
  let transportType: UInt32

  var isHDMIOrDisplayPort: Bool {
    self.transportType == kAudioDeviceTransportTypeHDMI || self.transportType == kAudioDeviceTransportTypeDisplayPort
  }

  static func defaultOutput() -> AudioOutputInfo? {
    var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var deviceID = AudioDeviceID(0)
    var size = UInt32(MemoryLayout<AudioDeviceID>.size)
    let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceID)
    guard status == noErr, deviceID != 0, let uid = Self.stringProperty(deviceID, selector: kAudioDevicePropertyDeviceUID), let name = Self.stringProperty(deviceID, selector: kAudioObjectPropertyName) else {
      return nil
    }
    let transport = Self.uint32Property(deviceID, selector: kAudioDevicePropertyTransportType) ?? 0
    return AudioOutputInfo(id: deviceID, uid: uid, name: name, canSetVolume: Self.deviceCanSetVolume(deviceID), transportType: transport)
  }

  static func deviceCanSetVolume(_ deviceID: AudioDeviceID) -> Bool {
    if app != nil, let device = app.coreAudio.defaultOutputDevice, device.id == deviceID {
      return device.canSetVirtualMainVolume(scope: .output) == true
    }
    var address = AudioObjectPropertyAddress(mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume, mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    if AudioObjectHasProperty(deviceID, &address) {
      var settable: DarwinBoolean = false
      if AudioObjectIsPropertySettable(deviceID, &address, &settable) == noErr, settable.boolValue {
        return true
      }
    }
    address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyVolumeScalar, mScope: kAudioObjectPropertyScopeOutput, mElement: kAudioObjectPropertyElementMain)
    if AudioObjectHasProperty(deviceID, &address) {
      var settable: DarwinBoolean = false
      if AudioObjectIsPropertySettable(deviceID, &address, &settable) == noErr, settable.boolValue {
        return true
      }
    }
    address.mElement = 1
    if AudioObjectHasProperty(deviceID, &address) {
      var settable: DarwinBoolean = false
      if AudioObjectIsPropertySettable(deviceID, &address, &settable) == noErr, settable.boolValue {
        return true
      }
    }
    return false
  }

  private static func stringProperty(_ objectID: AudioObjectID, selector: AudioObjectPropertySelector) -> String? {
    var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var size = UInt32(MemoryLayout<CFString?>.size)
    var value: CFString = "" as CFString
    let status = withUnsafeMutablePointer(to: &value) { pointer in
      AudioObjectGetPropertyData(objectID, &address, 0, nil, &size, pointer)
    }
    guard status == noErr else {
      return nil
    }
    return value as String
  }

  private static func uint32Property(_ objectID: AudioObjectID, selector: AudioObjectPropertySelector) -> UInt32? {
    var address = AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var size = UInt32(MemoryLayout<UInt32>.size)
    var value: UInt32 = 0
    let status = AudioObjectGetPropertyData(objectID, &address, 0, nil, &size, &value)
    return status == noErr ? value : nil
  }
}

enum SoftwareVolumeError: LocalizedError {
  case createTap(OSStatus)
  case createAggregate(OSStatus)
  case createIOProc(OSStatus)
  case startDevice(OSStatus)
  case missingProcessObject

  var errorDescription: String? {
    switch self {
    case let .createTap(status):
      return "Could not create the system audio tap (\(status)). System Audio Recording permission may have been denied."
    case let .createAggregate(status):
      return "Could not create the software volume aggregate device (\(status))."
    case let .createIOProc(status):
      return "Could not start software volume playback (\(status))."
    case let .startDevice(status):
      return "Could not start the software volume device (\(status))."
    case .missingProcessObject:
      return "Could not identify the MonitorControl audio process."
    }
  }
}

private final class SoftwareVolumeEngine {
  let deviceUID: String
  private var tapID = AudioObjectID(kAudioObjectUnknown)
  private var aggregateID = AudioObjectID(kAudioObjectUnknown)
  private var ioProcID: AudioDeviceIOProcID?
  private let gainState: UnsafeMutablePointer<Float>
  private let ioQueue = DispatchQueue(label: "MonitorControl.softwareVolume.io", qos: .userInteractive)

  @available(macOS 14.2, *)
  init(deviceUID: String, deviceName: String, initialGain: Float) throws {
    self.deviceUID = deviceUID
    self.gainState = UnsafeMutablePointer<Float>.allocate(capacity: 2)
    self.gainState[0] = initialGain
    self.gainState[1] = initialGain
    do {
      try self.start(deviceName: deviceName)
    } catch {
      self.stop()
      throw error
    }
  }

  deinit {
    self.stop()
    self.gainState.deallocate()
  }

  func setTargetGain(_ gain: Float) {
    self.gainState[0] = gain
  }

  func stop() {
    if self.aggregateID != kAudioObjectUnknown, let ioProcID = self.ioProcID {
      AudioDeviceStop(self.aggregateID, ioProcID)
      AudioDeviceDestroyIOProcID(self.aggregateID, ioProcID)
    }
    self.ioProcID = nil
    if self.aggregateID != kAudioObjectUnknown {
      AudioHardwareDestroyAggregateDevice(self.aggregateID)
      self.aggregateID = AudioObjectID(kAudioObjectUnknown)
    }
    if #available(macOS 14.2, *), self.tapID != kAudioObjectUnknown {
      AudioHardwareDestroyProcessTap(self.tapID)
      self.tapID = AudioObjectID(kAudioObjectUnknown)
    }
  }

  @available(macOS 14.2, *)
  private func start(deviceName: String) throws {
    let excluded = Self.currentProcessObjectIDs()
    let description = CATapDescription(stereoGlobalTapButExcludeProcesses: excluded)
    description.name = "MonitorControl Software Volume"
    description.isPrivate = true
    description.muteBehavior = CATapMuteBehavior.mutedWhenTapped
    var tapID = AudioObjectID(kAudioObjectUnknown)
    let tapStatus = AudioHardwareCreateProcessTap(description, &tapID)
    guard tapStatus == noErr, tapID != kAudioObjectUnknown else {
      throw SoftwareVolumeError.createTap(tapStatus)
    }
    self.tapID = tapID

    let tapUID = description.uuid.uuidString
    let aggregate: [String: Any] = [
      kAudioAggregateDeviceNameKey: "MonitorControl Software Volume (\(deviceName))",
      kAudioAggregateDeviceUIDKey: "app.monitorcontrol.softwarevolume.\(UUID().uuidString)",
      kAudioAggregateDeviceMainSubDeviceKey: self.deviceUID,
      kAudioAggregateDeviceIsPrivateKey: true,
      kAudioAggregateDeviceIsStackedKey: false,
      kAudioAggregateDeviceTapAutoStartKey: true,
      kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: self.deviceUID]],
      kAudioAggregateDeviceTapListKey: [[
        kAudioSubTapDriftCompensationKey: true,
        kAudioSubTapUIDKey: tapUID,
      ]],
    ]
    var aggregateID = AudioObjectID(kAudioObjectUnknown)
    let aggregateStatus = AudioHardwareCreateAggregateDevice(aggregate as CFDictionary, &aggregateID)
    guard aggregateStatus == noErr, aggregateID != kAudioObjectUnknown else {
      throw SoftwareVolumeError.createAggregate(aggregateStatus)
    }
    self.aggregateID = aggregateID

    let gainState = self.gainState
    var ioProcID: AudioDeviceIOProcID?
    let ioStatus = AudioDeviceCreateIOProcIDWithBlock(&ioProcID, aggregateID, self.ioQueue) { _, inputData, _, outputData, _ in
      SoftwareVolumeEngine.render(input: inputData, output: outputData, gainState: gainState)
    }
    guard ioStatus == noErr, let ioProcID = ioProcID else {
      throw SoftwareVolumeError.createIOProc(ioStatus)
    }
    self.ioProcID = ioProcID
    Self.enableOnlyTapInputStreams(deviceID: aggregateID, ioProcID: ioProcID)

    let startStatus = AudioDeviceStart(aggregateID, ioProcID)
    guard startStatus == noErr else {
      throw SoftwareVolumeError.startDevice(startStatus)
    }
  }

  private static func currentProcessObjectIDs() -> [AudioObjectID] {
    var pid = getpid()
    var address = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    var processObject = AudioObjectID(kAudioObjectUnknown)
    var size = UInt32(MemoryLayout<AudioObjectID>.size)
    let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, UInt32(MemoryLayout<pid_t>.size), &pid, &size, &processObject)
    guard status == noErr, processObject != kAudioObjectUnknown else {
      return []
    }
    return [processObject]
  }

  private static func enableOnlyTapInputStreams(deviceID: AudioObjectID, ioProcID: AudioDeviceIOProcID) {
    var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreams, mScope: kAudioObjectPropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
    var size: UInt32 = 0
    guard AudioObjectGetPropertyDataSize(deviceID, &address, 0, nil, &size) == noErr, size > 0 else {
      return
    }
    let streamCount = Int(size) / MemoryLayout<AudioObjectID>.size
    guard streamCount > 0 else {
      return
    }
    let usageSize = MemoryLayout<AudioHardwareIOProcStreamUsage>.size + (streamCount - 1) * MemoryLayout<UInt32>.size
    let raw = UnsafeMutableRawPointer.allocate(byteCount: usageSize, alignment: MemoryLayout<AudioHardwareIOProcStreamUsage>.alignment)
    defer { raw.deallocate() }
    raw.initializeMemory(as: UInt8.self, repeating: 0, count: usageSize)
    raw.storeBytes(of: unsafeBitCast(ioProcID, to: UnsafeMutableRawPointer.self), as: UnsafeMutableRawPointer.self)
    raw.storeBytes(of: UInt32(streamCount), toByteOffset: MemoryLayout<UnsafeMutableRawPointer>.size, as: UInt32.self)
    let flagsOffset = MemoryLayout<UnsafeMutableRawPointer>.size + MemoryLayout<UInt32>.size
    let flags = raw.advanced(by: flagsOffset).assumingMemoryBound(to: UInt32.self)
    for index in 0 ..< streamCount {
      // Keep the last input stream, which is the process tap. Earlier streams can be device inputs.
      flags[index] = index == streamCount - 1 ? 1 : 0
    }
    var usageAddress = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyIOProcStreamUsage, mScope: kAudioObjectPropertyScopeInput, mElement: kAudioObjectPropertyElementMain)
    _ = AudioObjectSetPropertyData(deviceID, &usageAddress, 0, nil, UInt32(usageSize), raw)
  }

  private static func render(input: UnsafePointer<AudioBufferList>, output: UnsafeMutablePointer<AudioBufferList>, gainState: UnsafeMutablePointer<Float>) {
    let inputs = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
    let outputs = UnsafeMutableAudioBufferListPointer(output)
    for buffer in outputs {
      if let data = buffer.mData {
        memset(data, 0, Int(buffer.mDataByteSize))
      }
    }
    // Prefer the tap stream: it is added after any hardware input streams.
    let tapInputs: [AudioBuffer] = {
      if inputs.count > 1 {
        return [inputs[inputs.count - 1]]
      }
      return Array(inputs)
    }()
    var inputChannelCount = 0
    for buffer in tapInputs {
      inputChannelCount += Int(buffer.mNumberChannels)
    }
    guard inputChannelCount > 0 else {
      return
    }
    let startGain = gainState[1]
    let endGain = gainState[0]
    gainState[1] = endGain
    var outputChannel = 0
    for outBuffer in outputs {
      let outChannels = max(Int(outBuffer.mNumberChannels), 1)
      guard let outData = outBuffer.mData?.assumingMemoryBound(to: Float.self) else {
        outputChannel += outChannels
        continue
      }
      let outFrames = Int(outBuffer.mDataByteSize) / (MemoryLayout<Float>.size * outChannels)
      if outChannels == 1, inputChannelCount >= 2 {
        Self.writeMonoMix(from: tapInputs, to: outData, frames: outFrames, startGain: startGain, endGain: endGain)
        outputChannel += 1
        continue
      }
      for channel in 0 ..< outChannels {
        var source = outputChannel
        if outputChannel >= inputChannelCount {
          source = inputChannelCount == 1 ? 0 : min(outputChannel % inputChannelCount, inputChannelCount - 1)
        }
        for inBuffer in tapInputs {
          let inChannels = Int(inBuffer.mNumberChannels)
          if source >= inChannels {
            source -= inChannels
            continue
          }
          guard let inData = inBuffer.mData?.assumingMemoryBound(to: Float.self), inChannels > 0 else {
            break
          }
          let inFrames = Int(inBuffer.mDataByteSize) / (MemoryLayout<Float>.size * inChannels)
          let frames = min(outFrames, inFrames)
          guard frames > 0 else {
            break
          }
          let step = frames > 1 ? (endGain - startGain) / Float(frames) : 0
          var gain = startGain
          for frame in 0 ..< frames {
            gain += step
            let sample = inData[frame * inChannels + source] * gain
            outData[frame * outChannels + channel] = max(-1, min(1, sample))
          }
          break
        }
        outputChannel += 1
      }
    }
  }

  private static func writeMonoMix(from tapInputs: [AudioBuffer], to outData: UnsafeMutablePointer<Float>, frames: Int, startGain: Float, endGain: Float) {
    guard let inBuffer = tapInputs.first, let inData = inBuffer.mData?.assumingMemoryBound(to: Float.self) else {
      return
    }
    let inChannels = max(Int(inBuffer.mNumberChannels), 1)
    let inFrames = Int(inBuffer.mDataByteSize) / (MemoryLayout<Float>.size * inChannels)
    let frameCount = min(frames, inFrames)
    guard frameCount > 0 else {
      return
    }
    let step = frameCount > 1 ? (endGain - startGain) / Float(frameCount) : 0
    var gain = startGain
    for frame in 0 ..< frameCount {
      gain += step
      let leftSample = inData[frame * inChannels]
      let rightSample = inChannels > 1 ? inData[frame * inChannels + 1] : leftSample
      outData[frame] = max(-1, min(1, ((leftSample + rightSample) * 0.5) * gain))
    }
  }
}
