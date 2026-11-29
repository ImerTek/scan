//
//  Item.swift
//  Scan
//
//  Created by Curtis Williams on 2026-11-29.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
