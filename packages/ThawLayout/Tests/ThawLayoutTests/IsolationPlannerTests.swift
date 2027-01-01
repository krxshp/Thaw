//
//  IsolationPlannerTests.swift
//  Project: Thaw
//
//  Copyright (Thaw) © 2026 Toni Förster
//  Licensed under the GNU GPLv3

import CoreGraphics
import MenuBarModel
import Testing
import ThawLayout

@Suite("Isolation visibility planning")
struct IsolationPlannerTests {
    private static func item(_ app: String, title: String = "Item-0", onScreen: Bool = true) -> MenuBarItem {
        item(tag: MenuBarItemTag(namespace: .string(app), title: title), onScreen: onScreen)
    }

    private static func item(tag: MenuBarItemTag, onScreen: Bool = true) -> MenuBarItem {
        MenuBarItem(
            tag: tag,
            windowID: 1,
            ownerPID: 1,
            sourcePID: 2,
            bounds: CGRect(x: 100, y: 0, width: 24, height: 24),
            title: nil,
            isOnScreen: onScreen
        )
    }

    @Test("Only shown items receive a temporary concealment")
    func shownItemsOnly() throws {
        let selected = Self.item("dev.example.selected")
        let shown = Self.item("dev.example.shown")
        let hidden = Self.item("dev.example.hidden", onScreen: false)
        let absent = Self.item("dev.example.absent", onScreen: false)
        let plan = try #require(IsolationPlanner.plan(
            target: selected.uniqueIdentifier,
            items: [shown, selected, hidden, absent],
            concealedIdentifiers: [hidden.canonicalIdentifier]
        ))

        #expect(plan.reveal.isEmpty)
        #expect(plan.conceal == [shown.uniqueIdentifier])
    }

    @Test("A hidden selection can be revealed without changing its saved section")
    func hiddenSelection() throws {
        let selected = Self.item("dev.example.selected", onScreen: false)
        let plan = try #require(IsolationPlanner.plan(
            target: selected.uniqueIdentifier,
            items: [selected],
            concealedIdentifiers: [selected.canonicalIdentifier]
        ))

        #expect(plan.reveal == [selected.uniqueIdentifier])
        #expect(plan.conceal.isEmpty)
    }

    @Test("Thaw controls and items the backend cannot conceal stay alone")
    func protectedItems() throws {
        let selected = Self.item("dev.example.selected")
        let clock = Self.item(tag: MenuBarItemTag(namespace: .menuBarAgent, title: "Clock"))
        let exitControl = Self.item(tag: ControlItemIdentifier.visible.tag)
        let divider = Self.item(tag: ControlItemIdentifier.hidden.tag)
        let positional = Self.item(tag: MenuBarItemTag(namespace: .menuBarAgent, title: "Item-2"))
        let plan = try #require(IsolationPlanner.plan(
            target: selected.uniqueIdentifier,
            items: [clock, exitControl, divider, positional, selected],
            concealedIdentifiers: [],
            fixedIdentifiers: [clock.canonicalIdentifier]
        ))

        #expect(plan.reveal.isEmpty)
        #expect(plan.conceal.isEmpty)
    }

    @Test("One Native switch keeps both an app item and its helper together")
    func targetSwitch() throws {
        let selected = Self.item("dev.example.selected", onScreen: false)
        let helper = Self.item("dev.example.selected.helper", onScreen: false)
        let companion = Self.item("dev.example.selected", title: "Item-1")
        let other = Self.item("dev.example.other")
        let members = [selected.canonicalIdentifier, helper.canonicalIdentifier, companion.canonicalIdentifier]
        let plan = try #require(IsolationPlanner.plan(
            target: selected.uniqueIdentifier,
            items: [selected, helper, companion, other],
            concealedIdentifiers: [selected.canonicalIdentifier, helper.canonicalIdentifier],
            sharedSwitches: MenuBarItemGroupPolicy.GroupSet(groups: [members])
        ))

        #expect(plan.reveal == [helper.uniqueIdentifier, selected.uniqueIdentifier])
        #expect(plan.conceal == [other.uniqueIdentifier])
        #expect(plan.companions == [helper.uniqueIdentifier, companion.uniqueIdentifier])
    }

    @Test("Concealing a switch must not take a protected companion with it")
    func protectedSwitch() throws {
        let selected = Self.item("dev.example.selected")
        let app = Self.item("dev.example.app")
        let helper = Self.item("dev.example.app.helper")
        let plan = try #require(IsolationPlanner.plan(
            target: selected.uniqueIdentifier,
            items: [selected, app, helper],
            concealedIdentifiers: [],
            fixedIdentifiers: [helper.canonicalIdentifier],
            sharedSwitches: MenuBarItemGroupPolicy.GroupSet(groups: [[app.canonicalIdentifier, helper.canonicalIdentifier]])
        ))

        #expect(plan.conceal.isEmpty)
    }

    @Test("A hidden companion that the backend cannot show makes its switch unavailable")
    func unavailableSwitch() {
        let selected = Self.item("dev.example.selected")
        let hidden = Self.item("dev.example.selected.helper", onScreen: false)

        #expect(IsolationPlanner.plan(
            target: selected.uniqueIdentifier,
            items: [selected, hidden],
            concealedIdentifiers: [hidden.canonicalIdentifier],
            fixedIdentifiers: [hidden.canonicalIdentifier],
            sharedSwitches: MenuBarItemGroupPolicy.GroupSet(groups: [[selected.canonicalIdentifier, hidden.canonicalIdentifier]])
        ) == nil)
    }

    @Test("A missing or ambiguous selection produces no changes")
    func unavailableTarget() {
        let other = Self.item("dev.example.other")
        let stale = Self.item("dev.example.selected", onScreen: false)
        let control = Self.item(tag: ControlItemIdentifier.visible.tag)

        for candidates in [[other], [other, stale], [other, stale, stale]] {
            #expect(IsolationPlanner.plan(
                target: stale.uniqueIdentifier,
                items: candidates,
                concealedIdentifiers: []
            ) == nil)
        }

        #expect(IsolationPlanner.plan(
            target: control.uniqueIdentifier,
            items: [other, control],
            concealedIdentifiers: []
        ) == nil)
    }

    @Test("An ambiguous inventory entry cannot accidentally claim a shared switch")
    func duplicateIdentifiers() throws {
        let selected = Self.item("dev.example.selected")
        let duplicated = Self.item("dev.example.app")
        let helper = Self.item("dev.example.app.helper")
        let other = Self.item("dev.example.other")
        let plan = try #require(IsolationPlanner.plan(
            target: selected.uniqueIdentifier,
            items: [selected, duplicated, helper, duplicated, other],
            concealedIdentifiers: [],
            sharedSwitches: MenuBarItemGroupPolicy.GroupSet(groups: [[duplicated.canonicalIdentifier, helper.canonicalIdentifier]])
        ))

        #expect(plan.conceal == [other.uniqueIdentifier])
        #expect(IsolationPlanner.plan(
            target: duplicated.uniqueIdentifier,
            items: [selected, duplicated, duplicated],
            concealedIdentifiers: []
        ) == nil)
    }
}
