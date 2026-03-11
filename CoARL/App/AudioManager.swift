//
//  AudioManager.swift
//  CoARL
//
//  Created by Benito Correa on 3/10/26.
//

import AVFoundation

class AudioManager {
    static let shared = AudioManager()
    
    private var player : AVAudioPlayer?
    
    func playSound(name: String, type: String, volume: Float, loop: Bool) {
        guard let url = Bundle.main.url(forResource: name, withExtension: type) else {
            print("Audio file not found")
            return
        }
        
        do {
            player = try AVAudioPlayer(contentsOf: url)
            player?.volume = volume // set the volume (between 0.0 - 1.0)
            player?.numberOfLoops = loop ? -1 : 0
            player?.prepareToPlay()
            player?.play()
        } catch {
            print("Audio error! \(error.localizedDescription)")
        }
    }
    
    func stopSound() {
        player?.stop()
    }
}
