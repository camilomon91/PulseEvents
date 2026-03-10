//
//  PulseEventsApp.swift
//  PulseEvents
//
//  Created by Camilo Montero on 2026-03-09.
//

import SwiftUI
import CoreData

@main
struct PulseEventsApp: App {
    let persistenceController = PersistenceController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.managedObjectContext, persistenceController.container.viewContext)
        }
    }
}
