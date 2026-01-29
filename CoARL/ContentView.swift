//
//  ContentView.swift
//  CoARL
//
//  Created by team 6 on 1/27/26.
//

import SwiftUI
import RealityKit
import RealityKitContent

struct ContentView: View {

    var body: some View {
        VStack {
            Model3D(named: "Fish_Animated", bundle: realityKitContentBundle) { model in
                        model.resizable()
                            .scaledToFit()
//                            .offset(z: -120) // for "Shiny_Fish"
                            .offset(z: -750) // for "Fish_Animated"
                    } placeholder: {
                        ProgressView()
                            .offset(z: -30)
                    }
    
            Text("Welcome to CoARL!")

            ToggleImmersiveSpaceButton()
        }
        .padding()
    }
}

#Preview(windowStyle: .automatic) {
    ContentView()
        .environment(AppModel())
}
