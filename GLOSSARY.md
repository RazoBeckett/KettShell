# Kett's Shell

A desktop shell for workspace navigation, system controls, desktop appearance, session locking, and speech dictation.

## Language

### Desktop surfaces

**Shell**:
The desktop environment provided by this project, including the **Bar**, **Wallpaper**, **Settings**, **Lock screen**, and **OSD**.
_Avoid_: Bar (when referring to the whole shell)

**Bar**:
The strip at the top of each screen containing **Workspace** navigation and **Bar pills** for status and controls.
_Avoid_: Taskbar, dock

**Bar pill**:
A compact status or control element in the **Bar**, such as the clock, volume, or battery indicator.
_Avoid_: Widget, module (when referring specifically to a bar element)

**Popout**:
An expanded control surface associated with a **Bar pill**; the shell has one active popout at a time across screens.
_Avoid_: Menu, popup (when referring specifically to this surface)

**Panel**:
The controls and information for a particular subject within a **Popout**, such as brightness, audio, Wi-Fi, Bluetooth, or battery.
_Avoid_: Popout (when referring to its subject-specific content)

**OSD**:
An on-screen display that provides transient feedback about volume, brightness, or **Dictation** status.
_Avoid_: Notification, toast

**Workspace**:
A desktop grouping of application windows represented by a numbered entry in the **Bar**.
_Avoid_: Screen, monitor

**Focused screen**:
The display currently receiving desktop focus, which determines the target of focus-dependent controls such as brightness adjustments.
_Avoid_: Primary screen (when referring to focus)

### Appearance and session

**Settings**:
The shell's preferences and the window for editing them, covering appearance, fonts, **Wallpaper**, **Lock screen**, and **Dictation**.
_Avoid_: Control center

**Wallpaper**:
The selected image used as the desktop background.
_Avoid_: Background (when referring specifically to the selected image)

**Wallpaper directory**:
The folder whose images, including images in its subfolders, form the available choices in the **Wallpaper picker**.
_Avoid_: Wallpaper library (when referring specifically to the source folder)

**Wallpaper picker**:
The surface for searching and selecting a **Wallpaper** from the **Wallpaper directory**.
_Avoid_: Wallpaper settings (when referring to the selection surface)

**Lock screen**:
The protected session surface that requires authentication before desktop access resumes.
_Avoid_: Screensaver, login screen

### Audio controls

**Output device**:
An audio destination available for playback, such as speakers or headphones.
_Avoid_: Sink (in product language)

**Input device**:
An audio source available for capture, such as a microphone.
_Avoid_: Source (in product language)

**Default output device**:
The selected **Output device** used by the shell's main playback volume and mute controls.
_Avoid_: Active device (without specifying input or output)

**Default input device**:
The selected **Input device** used by the shell's main capture volume and mute controls and by **Dictation**.
_Avoid_: Active microphone (when referring to a source that may not be a microphone)

**Application stream**:
An individual application's playback audio, with volume and mute controls separate from those of the **Output device**.
_Avoid_: Device, application volume (when referring to the stream itself)

**Audio mixer**:
The audio **Panel** view containing default device controls and individual **Application streams**.
_Avoid_: Volume slider (when referring to the whole view)

### Connectivity and power

**Wi-Fi network**:
A wireless network available for connection or currently connected through the shell's Wi-Fi controls.
_Avoid_: Wi-Fi device (when referring to the network)

**Bluetooth device**:
A nearby or known peripheral available for pairing or connection through the shell's Bluetooth controls.
_Avoid_: Paired device (unless pairing is specifically established)

**Power profile**:
A system power policy selected in the battery **Panel**, with Power Save, Balanced, and Performance choices.
_Avoid_: Battery mode

### Dictation

**Dictation**:
The speech-to-text feature that captures audio from the **Default input device** and delivers a **Transcript** to the focused application or clipboard.
_Avoid_: AI (when referring specifically to speech dictation)

**Dictation attempt**:
One use of **Dictation**, from activation through completion, failure, or cancellation, including recognition and delivery of any resulting **Transcript**.
_Avoid_: Utterance (when referring to the whole attempt)

**Utterance**:
The speech captured during one **Dictation** recording, from its start until manual or silence-based stopping.
_Avoid_: Transcript (when referring to the spoken input)

**Transcript**:
The text recognized from an **Utterance**, including provisional words while recording and the resulting text when recording ends.
_Avoid_: Recording (when referring to text)

**Dictation history**:
The retained record of completed **Dictation** attempts, including their text, outcome, and usage information.
_Avoid_: Audio archive, chat history

**History retention**:
The age limit for entries in **Dictation history**; a value of zero means entries have no age-based expiry.
_Avoid_: Recording retention

**Smart formatting**:
The **Dictation** preference for formatting recognized numbers, dates, and paragraphs in a **Transcript**.
_Avoid_: Punctuation (when referring to formatting beyond punctuation)
