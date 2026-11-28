import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var scheduler: NotificationScheduler
    @EnvironmentObject private var store: WordStore

    @AppStorage(Prefs.remindersEnabled) private var enabled = true
    @AppStorage(Prefs.startMinutes) private var start = 8 * 60
    @AppStorage(Prefs.endMinutes) private var end = 22 * 60
    @AppStorage(Prefs.intervalMinutes) private var interval = 30
    @AppStorage(Prefs.recallCount) private var recall = 4
    @AppStorage(Prefs.eveningMinutes) private var evening = 20 * 60
    @AppStorage(Prefs.reminderSound) private var sound = false
    @AppStorage(Prefs.pausedDay) private var pausedDay = ""
    @AppStorage(Prefs.suggestionsEnabled) private var suggestionsOn = true
    @AppStorage(Prefs.suggestionNotify) private var suggestionNotify = true
    @AppStorage(Prefs.sayingsPerDay) private var sayingsPerDay = 3
    @AppStorage(Prefs.workplacePerDay) private var workplacePerDay = 3

    @State private var launchAtLogin = LoginItem.isEnabled
    @State private var loginError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Settings")
                .font(.system(size: 40, weight: .bold, design: .serif))
                .padding(.horizontal, 44)
                .padding(.top, 52)

            Form {
                Section {
                    HStack {
                        Label(statusText, systemImage: statusIcon).foregroundStyle(statusColor)
                        Spacer()
                        if scheduler.authorization == .notDetermined {
                            Button("Allow notifications") { scheduler.requestAuthorization() }
                        } else if scheduler.authorization == .denied {
                            Button("Open System Settings") {
                                NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                            }
                        }
                    }
                    Toggle("Enable reminders", isOn: $enabled)
                    if pausedDay == Prefs.dayKey(Date()) {
                        HStack {
                            Text("Today's word reminders are paused")
                            Spacer()
                            Button("Resume") { Prefs.resume(); pausedDay = ""; scheduler.reschedule() }
                        }
                    }
                } header: {
                    Text("Notifications")
                } footer: {
                    Text("\(scheduler.upcomingToday) reminders still scheduled for today.")
                }

                Section("Word of the day") {
                    DatePicker("Active from", selection: timeBinding($start), displayedComponents: .hourAndMinute)
                    DatePicker("Until", selection: timeBinding($end), displayedComponents: .hourAndMinute)
                    Picker("Remind me every", selection: $interval) {
                        ForEach([15, 30, 45, 60, 90, 120], id: \.self) { m in
                            Text(m < 60 ? "\(m) minutes" : m == 60 ? "hour" : "\(Double(m) / 60, specifier: "%g") hours").tag(m)
                        }
                    }
                    Toggle("Play a sound", isOn: $sound)
                }

                Section {
                    Stepper(value: $recall, in: 0...8) {
                        HStack {
                            Text("Past words per day")
                            Spacer()
                            Text(recall == 0 ? "Off" : "\(recall)").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                } header: {
                    Text("Resurface")
                } footer: {
                    Text("Older words pop up at random times through the day — spaced repetition, without the homework.")
                }

                Section {
                    Toggle("Show a suggested word each day", isOn: $suggestionsOn)
                    Toggle("Send it as a morning notification", isOn: $suggestionNotify)
                        .disabled(!suggestionsOn)
                } header: {
                    Text("Daily suggestion")
                } footer: {
                    Text("A useful everyday word or phrase from a built-in deck of \(Suggestions.all.count), never one already in your collection. Arrives 10 minutes after your active hours begin.")
                }

                Section {
                    Stepper(value: $sayingsPerDay, in: 0...8) {
                        HStack {
                            Label("Proverbs & idioms", systemImage: Shelf.sayings.icon)
                            Spacer()
                            Text(sayingsPerDay == 0 ? "Off" : "\(sayingsPerDay) a day").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                    Stepper(value: $workplacePerDay, in: 0...8) {
                        HStack {
                            Label("Workplace phrases", systemImage: Shelf.workplace.icon)
                            Spacer()
                            Text(workplacePerDay == 0 ? "Off" : "\(workplacePerDay) a day").foregroundStyle(.secondary).monospacedDigit()
                        }
                    }
                } header: {
                    Text("Library reminders")
                } footer: {
                    Text("Spread through your active hours. New items show up first for their first three days, then the reminders work through your whole shelf over time.")
                }

                Section {
                    DatePicker("Remind me at", selection: timeBinding($evening), displayedComponents: .hourAndMinute)
                } header: {
                    Text("Evening nudge")
                } footer: {
                    Text("Only sent if you haven't logged a word yet. You can reply to it directly to add one.")
                }

                Section("General") {
                    Toggle("Open WordLog at login", isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { _, on in
                            do { try LoginItem.set(on); loginError = nil }
                            catch {
                                loginError = "Couldn't change login item. Move WordLog to /Applications and try again."
                                launchAtLogin = LoginItem.isEnabled
                            }
                        }
                    if let loginError { Text(loginError).font(.caption).foregroundStyle(.red) }
                    HStack {
                        Button("Send a test notification") { scheduler.sendTest() }
                        Spacer()
                        Button("Show data in Finder") { NSWorkspace.shared.open(store.dataFolderURL) }
                    }
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: 760, alignment: .leading)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: enabled) { scheduler.reschedule() }
        .onChange(of: start) { if end < start { end = start }; scheduler.reschedule() }
        .onChange(of: end) { if end < start { start = end }; scheduler.reschedule() }
        .onChange(of: interval) { scheduler.reschedule() }
        .onChange(of: recall) { scheduler.reschedule() }
        .onChange(of: evening) { scheduler.reschedule() }
        .onChange(of: sound) { scheduler.reschedule() }
        .onChange(of: suggestionsOn) { scheduler.reschedule() }
        .onChange(of: suggestionNotify) { scheduler.reschedule() }
        .onChange(of: sayingsPerDay) { scheduler.reschedule() }
        .onChange(of: workplacePerDay) { scheduler.reschedule() }
        .task { await scheduler.refreshAuthorization(); launchAtLogin = LoginItem.isEnabled }
    }

    private var statusText: String {
        switch scheduler.authorization {
        case .authorized, .provisional, .ephemeral: return "Notifications allowed"
        case .denied: return "Notifications are blocked in System Settings"
        default: return "Notifications not set up yet"
        }
    }
    private var statusIcon: String {
        scheduler.authorization == .authorized ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
    }
    private var statusColor: Color { scheduler.authorization == .authorized ? .green : .orange }
}
