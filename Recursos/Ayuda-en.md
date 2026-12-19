# MacAlarm Help

MacAlarm watches your Mac while you're away. With the alarm **armed**, if someone **closes the lid** or **unplugs the
charger**, you get a Telegram message and, if you've turned it on, a siren sounds at full volume.

## Before using it for the first time

**1. Permission to keep the Mac awake.** With the lid closed the Mac would go to sleep and the alarm couldn't sound or
send alerts. MacAlarm prevents that while armed, and for that it needs a system rule that you set up only once. Open
the **Terminal** app and type:

    sudo visudo -f /etc/sudoers.d/macalarm

It will ask for your password. Press `i`, paste this line (replace `username` with your user name: `whoami` tells you):

    username ALL=(root) NOPASSWD: /usr/bin/pmset disablesleep 0, /usr/bin/pmset disablesleep 1

and save: `Esc`, type `:wq` and press Return. If "What now?" appears, the line has a mistake: press `e` to fix it.
The rule only allows this: keeping the Mac awake or putting it back as it was.

**2. Telegram bot.** In Telegram, talk to **@BotFather**, type `/newbot` and follow the steps: at the end it gives you
a **token**. Then send any message to your new bot. To find your **chat ID**, open
`https://api.telegram.org/bot<TOKEN>/getUpdates` in the browser (with your token) and look for the number in
`"chat":{"id":…}`.

**3. MacAlarm settings.** In **Settings → Telegram**, enter the token and the chat ID and press **Save and send a test
message**: it should arrive right away. The token is stored in the macOS Keychain, never in plain text. The first
time, macOS may ask whether MacAlarm can use the Keychain: press **Always Allow**.

MacAlarm opens by itself when you log in; if you don't want that, turn it off in **Settings → General**.

**Language.** In **Settings → General** you choose the app's language: Basque, Spanish or English. It changes the menu,
the settings, this help and new Telegram messages straight away.

## Arming and disarming

- **Arm**: menu bar menu (the shield) → **Arm Alarm**, or with the keyboard shortcut if you've set one.
- **Disarm**: **unlock the screen** (Touch ID or password) and it disarms by itself, even if it has already gone off.
  You can also do it from the menu or the shortcut, which likewise ask for Touch ID or password: that way nobody else
  can turn it off. Identifying yourself like this on the Mac always stops everything, the emergency alarm included.
- While it's armed you can't quit the app: disarm it first. Nor while the emergency alarm is sounding: silence it first.

The icon shows the state: empty shield = disarmed; with a padlock = armed (or waiting); with an exclamation mark =
**it has gone off**.

When arming, MacAlarm checks that it can reach Telegram. If there's no connection it asks whether you want to arm
anyway: the siren will work, but the message won't go out until the network is back.

## What sets it off

**Power decides**, always the same way, with nothing to choose:

- **Plugged in**: it watches the charger. It goes off when it's **unplugged** (from the Mac or the wall). The lid doesn't matter.
- **Unplugged**: it watches the lid. It goes off when the lid goes from **open to closed**. Opening it doesn't set it off.

You can arm before plugging in: as soon as you plug it in it starts watching the charger
and you get "🔌 Plugged in"; if you unplug it before it starts watching, "🔌 Unplugged" and it goes back to
watching the screen. If it goes off and someone **plugs it back in**, the alarm goes quiet (even if they also
closed the lid), you get "🔌 Plugged back in and alarm silenced" and **it stays armed**: if they unplug it again, it goes off again. So if
someone unplugs it by mistake in the library, it stops sounding once plugged in again; and while it's plugged in, you
know the Mac is still there. It's only disarmed by unlocking the screen or from Telegram.

Even though it doesn't set off the alarm, opening or closing the lid while it's watching reaches you on Telegram as
"ℹ️ Screen opened" or "ℹ️ Screen closed", just so you know.

## When it watches: only with the screen locked

After arming it stays **waiting**, and starts watching when you lock the screen (⌃⌘Q or by closing the lid). Unlocking
it disarms it; next time you'll have to arm it again.

It needs the Mac to require the password **immediately** when the display turns off (System Settings → Lock Screen):
otherwise closing the lid doesn't lock it and the alarm doesn't start watching.

**Leaving the Mac with the lid closed.** You can arm it and close the lid yourself: closing it locks the screen and the
alarm starts watching **with the lid already closed**. From then on:

- **unplugging the charger** sets it off;
- without the charger, **opening the lid** doesn't set it off, but **opening and closing it again** does.

If you leave it closed **without the charger**, nothing will warn you that it's being taken until someone opens it and
closes it again. To leave it closed, leave it **plugged in**.

## Arming and disarming from Telegram

Below the chat with your bot there are always two buttons: **Arm Alarm** or **Disarm Alarm** (also while waiting or after it has
gone off), and another one showing whether "Stay awake" is on ("☀️ … ON" / "🌙 … OFF"); pressing it switches it. You
can also type `/armar` or `/desarmar`. Disarming stops
the siren and you get "✅ Disarmed"; it's useful, for example, to pick up the Mac and unplug it without setting it off.
While it's arming or switching "Stay awake" you get "⏳ …" and that button disappears until it's done. Commands only
work when you write them in your private chat with the bot (the chat ID in Settings).

**The chat cleans itself up.** Whatever you write or press is deleted as soon as MacAlarm reads it, and only the bot's
latest messages remain: the alarm state with what has happened during this arming (lid, power, alerts…), the "Stay
awake" state and, while it's sounding, the emergency one. Passing messages ("⏳ Arming…", "It was already armed", the
press countdown, errors) are deleted with the next one. When disarming, everything from that arming is deleted and
"✅ Disarmed" remains. Telegram doesn't allow deleting messages older than 48 hours: those stay.

**Is it connected?** While armed, the chat shows "🟢 Connected" with a time the Mac updates every 10 seconds. If the
time stops moving, the Mac has lost its connection: without a network it can't report the outage. When you disarm,
the message goes away.

A command is only carried out if the Mac receives it within a minute. If it was asleep or offline, when it receives it
it replies "⚠️ Not done: …" and you can press the button again.

**Emergency alarm**: with the alarm armed, **🔴 Turn on emergency alarm** appears above Disarm. Press it 5 times within
10 seconds (it tells you how many are left) and the "Siren" sound plays at full volume, even if the siren is turned
off in Settings or you've chosen another sound (that setting isn't changed). Disarming from Telegram doesn't stop it:
it's silenced by pressing **🟢 Turn off emergency alarm** twice within 10 seconds, or by identifying yourself on the Mac
(unlocking the screen with Touch ID or password, or with **Disarm…** in the menu or the shortcut), which always stops
everything. While it's sounding, the Mac doesn't sleep.

**Stay awake** (MacAlarm menu): when disarmed, the Mac sleeps when you close the lid and while asleep it doesn't
respond to Telegram. With this switch on it never sleeps, so you can arm it with the button even with the lid closed.
Closing the lid still locks the screen, and so does arming from Telegram. It turns off when you quit the app or
restart. While it's on it uses battery: don't leave it like that inside a backpack.

## When it goes off

- **Telegram**: always, with no option to turn it off. The message says what happened (lid or charger) and when. If the other cause then happens too, a second message arrives.
- **Siren** (if turned on): it plays **through the Mac's speakers at full volume**, even if the Mac is muted or has
  headphones connected, and even with the lid closed. It repeats until you disarm. You can choose the sound in
  Settings.
- If there's no network, the message waits in a queue and is sent as soon as it's back, even if you've already
  disarmed. When arming you also get "🔒 Armed" (with what it's watching) and when disarming, "✅ Disarmed".

## Important warnings

- **Don't carry the Mac armed inside a backpack or sleeve.** When armed it doesn't sleep even with the lid closed, and
  shut in it can **overheat** and drain the battery.
- When disarming (unless "Stay awake" is on) and when quitting the app, the Mac goes back to sleeping normally. If the
  app crashed while armed, a small watchdog process restores it by itself.

## What MacAlarm can't do

- It doesn't detect the Mac being moved or lifted (these Macs have no usable motion sensor).
- It can't stop someone switching it off by holding the power button for about 10 s: that's a hardware shutdown.
  If they closed the lid or unplugged the charger first, the alert will already have gone out.
- It doesn't alert you if the Mac is forced off (power button held down) or the battery runs out.
- It doesn't show alerts on screen: the alert is the Telegram message and the siren.

## If something goes wrong

- **"Can't turn off the Mac's sleep"**: the rule from step 1 is missing or has a mistake. Check it in Terminal with
  `sudo -k; sudo -n /usr/bin/pmset disablesleep 0 && echo ok`: it should say "ok" without asking for a password.
- **"Can't reach Telegram"**: check the connection; if it's a hotel or café network, open the browser first to accept
  its terms.
- **"Telegram replied 401" or "404"**: the token is wrong. **"400: chat not found"**: the chat ID is wrong, or you
  haven't written to your bot yet.
- **History**: MacAlarm records every arming, alarm and message sent in
  `~/Library/Application Support/MacAlarm/registro.jsonl`.
