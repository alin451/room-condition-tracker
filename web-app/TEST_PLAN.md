# Test plan - Classroom Monitor web app

Setup: app running (`flutter run -d chrome`) or the live site, one staff
account, one viewer account, one private/incognito window (visitor), and the
simulator `tools/fake_esp.py` or the real board.
Fill in Result with Pass / Fail and the date.

| ID | Req | Steps | Expected result | Result |
|---|---|---|---|---|
| T1 | NFR16 | Open the site in a private window (not signed in). | Dashboard and History load without signing in. Team shows "Sign in to see the team board". Threshold boxes are disabled. | |
| T2 | NFR16 | Visitor: press "Staff sign in", try a wrong password. | Error message; app is still usable after pressing back. | |
| T3 | NFR16 | Sign in as viewer, open Settings. | Role shows Viewer; threshold boxes are disabled. | |
| T4 | FR1 / FR8 | Run `fake_esp.py 120` (or press the board's button) and watch Dashboard. | Status = Recording; cards, 3-light and charts update every ~2 s. | |
| T5 | Temp | During T4, compare the temperature card with the simulator output (or the board's LCD in C). | Card shows F = C x 9/5 + 32 (22.0 C -> 71.6 F). Settings switch to C shows the board's value. | |
| T6 | NFR9 | During T4, watch the charts. | A new point appears within seconds of each reading; the time axis shows clock times. | |
| T7 | FR5 | Stop the simulator (Ctrl+C) or press the board's button again; wait 70 s. | Dashboard shows "Not recording" with the time of the last reading; no alert banner. | |
| T8 | FR7 | Staff sets Sound "Yellow from" to 40 and "Red above" to 50, saves; run a simulation. | Red ALERT banner and alert log entries. Press Reset to defaults and Save afterwards. | |
| T9 | FR3 | Signed in: press "Notify team" on the alert banner. | Red notice on the Team tab; the other user's Team icon shows an unread badge. Visitors do not see the button. | |
| T10 | NFR14 | History: try Last hour, Today, Yesterday, and a custom From/To. | Only readings inside the chosen range appear; summary shows the range, count and averages. | |
| T11 | NFR14 | History: pick a range with no readings. | "No readings in this time range." | |
| T12 | NFR17 | History: click the copy icon, paste into Excel or Notepad. | CSV with header row and one line per reading (temp_f in F). | |
| T13 | Added | Board: unplug Wi-Fi (or stop the hotspot) while recording for 1 min, then reconnect. | After reconnecting, History for that minute fills in (the board uploads its saved queue). | |
| T14 | All | Real board: press the button, record 2 minutes, press it again. | Dashboard: Recording -> Not recording; History "Last hour" shows those 2 minutes. | |
| T15 | NFR17 | Real board: two recordings in the same room conditions. | Averages in History agree within the sensor accuracy (NFR11-13). | |
