pragma Singleton
import QtQuick
import Quickshell

// The one clock of the shell: every place that shows the time changes in the same frame.
// It ticks each full minute, and each full second while something shows seconds.
Singleton {
    id: root
    property int secondUsers: 0
    readonly property date date: clock.date
    readonly property int hours: clock.hours
    readonly property int minutes: clock.minutes
    // After sleep: the timer inside SystemClock stands still while the machine sleeps.
    signal woke

    function wake() {
        clock.enabled = false;
        clock.enabled = true;
        woke();
    }
    SystemClock {
        id: clock
        precision: root.secondUsers > 0 ? SystemClock.Seconds : SystemClock.Minutes
    }
}
