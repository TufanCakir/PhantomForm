//
//  ContentView.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct ContentView: View {

    @State private var showExporter = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.backgroundBlack
                    .ignoresSafeArea()

                VStack {
                    PhantomFormGreenTitle()
                }

                NavigationLink("App Icon Export") {
                    Button("Export") {
                        showExporter = true
                    }
                }
                .padding(.top, 300)
                .font(.system(size: 50))
                .foregroundStyle(.white)
                .buttonStyle(.borderedProminent)
                .tint(.green)
            }
        }
        .sheet(isPresented: $showExporter) {
            IconExporterView()
        }
    }
}

#Preview {
    ContentView()
}
