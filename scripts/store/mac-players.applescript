-- Run by store-screenshots-mac.sh inside `tell process "Turnkeeper"`: opens the Mac's player screen, the Players
-- window, and gives it the 1440x900 frame the capture looks for. The board window moves aside, a little smaller.
click menu item "Players" of menu "Window" of menu bar 1
delay 4
set size of window "Turnkeeper" to {1400, 860}
set position of window "Turnkeeper" to {20, 40}
set position of window "Players" to {300, 60}
set size of window "Players" to {1440, 900}
perform action "AXRaise" of window "Players"
