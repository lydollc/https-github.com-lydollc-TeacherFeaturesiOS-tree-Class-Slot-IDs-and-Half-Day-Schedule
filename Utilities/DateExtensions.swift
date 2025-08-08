//
//  DateExtensions.swift
//  TFGlenbardWatch
//
//  Created by Brendan McCormack on 8/14/25.
//

import Foundation

extension Date {
    static func from(hour: Int, minute: Int) -> Date {
        var dateComponents = DateComponents()
        dateComponents.hour = hour
        dateComponents.minute = minute
        return Calendar.current.date(from: dateComponents)!
    }
}
