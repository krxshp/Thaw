//
//  IsolationPlanner.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import MenuBarModel

/// Plans temporary visibility changes from one complete menu bar inventory.
public nonisolated enum IsolationPlanner {
    public struct Plan: Equatable, Sendable {
        /// Concealed items to show. Shared-switch companions come before the selection.
        public let reveal: [String]
        /// Shown items to temporarily conceal, in inventory order.
        public let conceal: [String]
        /// Other items that must share the selected item's visibility.
        public let companions: [String]
    }

    /// Pass canonical keys in both identifier sets and the shared switches.
    /// Fixed items have visibility the active backend or another owner must retain.
    /// An empty switch set treats all items as independently controllable.
    /// Returns nil if the selection or one of its companions cannot be shown reliably.
    public static func plan(
        target: String,
        items: [MenuBarItem],
        concealedIdentifiers: Set<String>,
        fixedIdentifiers: Set<String> = [],
        sharedSwitches: MenuBarItemGroupPolicy.GroupSet = .empty
    ) -> Plan? {
        let selection = MenuBarItemTag.canonicalPersistentIdentifier(target)
        let entries = items.map { item in
            let key = item.canonicalIdentifier
            return Entry(
                identifier: item.uniqueIdentifier,
                key: key,
                group: sharedSwitches.groupIndex(of: key),
                isConcealed: concealedIdentifiers.contains(key),
                isOnScreen: item.isOnScreen,
                mayChange: isAddressable(item) && !fixedIdentifiers.contains(key)
            )
        }
        let counts = Dictionary(grouping: entries, by: \.key)
        guard let matches = counts[selection], matches.count == 1,
              let selected = matches.first, selected.mayChange,
              selected.isOnScreen || selected.isConcealed
        else { return nil }

        // Native switches can conceal every member together. A switch with an
        // ambiguous or protected member must stay alone.
        let fixedGroups = Set(entries.compactMap { entry in
            !entry.mayChange || counts[entry.key]?.count != 1 ? entry.group : nil
        })
        var reveal = [String]()
        var conceal = [String]()
        var companions = [String]()
        for entry in entries where entry.key != selection {
            if let group = entry.group, group == selected.group {
                guard counts[entry.key]?.count == 1, entry.isOnScreen || entry.isConcealed else { return nil }
                if entry.isConcealed {
                    guard entry.mayChange else { return nil }
                    reveal.append(entry.identifier)
                }
                companions.append(entry.identifier)
                continue
            }
            guard entry.mayChange, counts[entry.key]?.count == 1,
                  entry.isOnScreen, !entry.isConcealed,
                  entry.group.map({ !fixedGroups.contains($0) }) ?? true
            else { continue }
            conceal.append(entry.identifier)
        }
        if selected.isConcealed {
            reveal.append(selected.identifier)
        }
        return Plan(reveal: reveal, conceal: conceal, companions: companions)
    }

    private struct Entry {
        let identifier: String
        let key: String
        let group: Int?
        let isConcealed: Bool
        let isOnScreen: Bool
        let mayChange: Bool
    }

    private static func isAddressable(_ item: MenuBarItem) -> Bool {
        item.tag.namespace.isString && !item.isControlItem && !item.isSystemClone
            && !item.isNativeOverflowControl && !item.tag.isUnnamedMenuBarAgentExtra
    }
}
