import AudioToolbox
import Foundation

/// Runs a silent AUHAL input unit on the default input device.
///
/// macOS only routes the AirPods stem-press gesture to processes with an
/// active input stream. Buffers are rendered and discarded; nothing is stored.
final class InputStreamKeeper {
    /// Client format sample rate this unit was built with (Hz).
    private(set) var sampleRate: Float64 = 0

    private var unit: AudioUnit?
    private var bufferList: UnsafeMutableAudioBufferListPointer?
    private var bufferCapacityBytes: UInt32 = 0

    init?(device: AudioDeviceID) {
        guard device != kAudioObjectUnknown else { return nil }

        var description = AudioComponentDescription(
            componentType: kAudioUnitType_Output,
            componentSubType: kAudioUnitSubType_HALOutput,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0)
        guard let component = AudioComponentFindNext(nil, &description) else { return nil }

        var instance: AudioUnit?
        guard AudioComponentInstanceNew(component, &instance) == noErr, let unit = instance else {
            return nil
        }
        self.unit = unit

        let uint32Size = UInt32(MemoryLayout<UInt32>.size)
        var enable: UInt32 = 1
        var disable: UInt32 = 0
        guard AudioUnitSetProperty(unit, kAudioOutputUnitProperty_EnableIO,
                                   kAudioUnitScope_Input, 1, &enable, uint32Size) == noErr,
              AudioUnitSetProperty(unit, kAudioOutputUnitProperty_EnableIO,
                                   kAudioUnitScope_Output, 0, &disable, uint32Size) == noErr
        else {
            tearDown()
            return nil
        }

        var boundDevice = device
        guard AudioUnitSetProperty(unit, kAudioOutputUnitProperty_CurrentDevice,
                                   kAudioUnitScope_Global, 0, &boundDevice,
                                   UInt32(MemoryLayout<AudioDeviceID>.size)) == noErr
        else {
            tearDown()
            return nil
        }

        var deviceFormat = AudioStreamBasicDescription()
        var formatSize = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        guard AudioUnitGetProperty(unit, kAudioUnitProperty_StreamFormat,
                                   kAudioUnitScope_Input, 1, &deviceFormat, &formatSize) == noErr
        else {
            tearDown()
            return nil
        }
        let channels = max(deviceFormat.mChannelsPerFrame, 1)
        var clientFormat = AudioStreamBasicDescription(
            mSampleRate: deviceFormat.mSampleRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagsNativeEndian
                | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved,
            mBytesPerPacket: 4,
            mFramesPerPacket: 1,
            mBytesPerFrame: 4,
            mChannelsPerFrame: channels,
            mBitsPerChannel: 32,
            mReserved: 0)
        sampleRate = clientFormat.mSampleRate
        guard AudioUnitSetProperty(unit, kAudioUnitProperty_StreamFormat,
                                   kAudioUnitScope_Output, 1, &clientFormat,
                                   UInt32(MemoryLayout<AudioStreamBasicDescription>.size)) == noErr
        else {
            tearDown()
            return nil
        }

        let capacityFrames: UInt32 = 8192
        bufferCapacityBytes = capacityFrames * 4
        let list = AudioBufferList.allocate(maximumBuffers: Int(channels))
        for i in 0..<Int(channels) {
            list[i] = AudioBuffer(
                mNumberChannels: 1,
                mDataByteSize: bufferCapacityBytes,
                mData: malloc(Int(bufferCapacityBytes)))
        }
        bufferList = list

        var callback = AURenderCallbackStruct(
            inputProc: { refCon, ioActionFlags, inTimeStamp, inBusNumber, inNumberFrames, _ in
                let keeper = Unmanaged<InputStreamKeeper>.fromOpaque(refCon).takeUnretainedValue()
                keeper.render(ioActionFlags, inTimeStamp, inBusNumber, inNumberFrames)
                return noErr
            },
            inputProcRefCon: Unmanaged.passUnretained(self).toOpaque())
        guard AudioUnitSetProperty(unit, kAudioOutputUnitProperty_SetInputCallback,
                                   kAudioUnitScope_Global, 0, &callback,
                                   UInt32(MemoryLayout<AURenderCallbackStruct>.size)) == noErr,
              AudioUnitInitialize(unit) == noErr,
              AudioOutputUnitStart(unit) == noErr
        else {
            tearDown()
            return nil
        }
        Log.audio.info("Input stream running on device \(device)")
    }

    private func render(
        _ ioActionFlags: UnsafeMutablePointer<AudioUnitRenderActionFlags>,
        _ inTimeStamp: UnsafePointer<AudioTimeStamp>,
        _ inBusNumber: UInt32,
        _ inNumberFrames: UInt32
    ) {
        guard let unit, let bufferList, inNumberFrames * 4 <= bufferCapacityBytes else { return }
        for i in 0..<bufferList.count {
            bufferList[i].mDataByteSize = bufferCapacityBytes
        }
        _ = AudioUnitRender(unit, ioActionFlags, inTimeStamp, inBusNumber, inNumberFrames,
                            bufferList.unsafeMutablePointer)
    }

    private func tearDown() {
        if let unit {
            AudioOutputUnitStop(unit)
            AudioUnitUninitialize(unit)
            AudioComponentInstanceDispose(unit)
            self.unit = nil
        }
        if let bufferList {
            for buffer in bufferList {
                free(buffer.mData)
            }
            free(bufferList.unsafeMutablePointer)
            self.bufferList = nil
        }
    }

    deinit {
        tearDown()
    }
}
