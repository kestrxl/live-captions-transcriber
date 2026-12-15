#Requires AutoHotkey v2.0
#SingleInstance Force

; Live Captions -> text file (single file, no libraries)
; F9 = start / stop recording
; Reads captions every 5 s (memory only), saves to the file every minute,
; on F9, or when Live Captions is closed.
; Tray icon: double-click opens the transcript folder; right-click for Sounds on/off

global Recording := false, OutFile := ""
global LastLine := "", LastText := "", Recent := [], Pending := []
global Sounds := true
global UIA := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
global TextCond := MakeTextCondition()

A_IconTip := "Captions: idle (F9 to record)"
A_TrayMenu.Add()
A_TrayMenu.Add("Open transcript folder", (*) => Run(A_ScriptDir))
A_TrayMenu.Add("Sounds", ToggleSounds)
A_TrayMenu.Check("Sounds")
A_TrayMenu.Default := "Open transcript folder"

F9:: Recording ? StopRec() : StartRec()

; ---------- Recording ----------

StartRec() {
    global Recording, OutFile
    if !WinExist("ahk_exe LiveCaptions.exe") {
        try Run "LiveCaptions.exe"
        if !WinWait("ahk_exe LiveCaptions.exe", , 5)
            return Notify("Live Captions not found")
    }
    OutFile := A_ScriptDir "\Transcript_" FormatTime(, "yyyyMMdd_HHmmss") ".txt"
    FileAppend "Live Captions transcript - " FormatTime(, "yyyy-MM-dd HH:mm") "`r`n"
        . "Source: Windows Live Captions (automatic speech recognition). "
        . "Expect misheard words and missing punctuation. No speaker labels.`r`n", OutFile, "UTF-8"
    Prime()
    Recording := true
    SetTimer Capture, 5000         ; read captions every 5 seconds (memory only)
    SetTimer Flush, 60000          ; write to the file every minute
    A_IconTip := "Captions: RECORDING (F9 to stop)"
    Notify("● Recording`nF9 to stop")
    PlaySound("Windows Hardware Insert.wav", 880)
}

StopRec(reason := "Stopped") {
    global Recording, OutFile, LastText
    SetTimer Capture, 0
    SetTimer Flush, 0
    try LastText := GetCaptionText()       ; if Live Captions is gone, use the last read
    Queue(NewLines(Sentences(LastText)))   ; include the held-back sentences
    Flush()
    FileAppend "`r`n`r`n[" reason " " FormatTime(, "HH:mm") "]`r`n", OutFile, "UTF-8"
    Recording := false
    A_IconTip := "Captions: idle (F9 to record)"
    Notify("■ " reason " - saved:`n" OutFile)
    PlaySound("tada.wav", 440)
    OutFile := ""
}

Capture() {
    global LastText
    static HoldBack := 2           ; Live Captions keeps editing the last couple of sentences
    try LastText := GetCaptionText()
    catch {
        if !WinExist("ahk_exe LiveCaptions.exe")
            StopRec("Live Captions closed")
        return
    }
    Queue(NewLines(Sentences(LastText), HoldBack))
}

Queue(lines) {                              ; hold new sentences in memory until the next save
    global LastLine
    for s in lines {
        Pending.Push(s)
        LastLine := s
        Remember(Key(s))
    }
}

Flush() {                                   ; write held sentences to the file
    global Pending
    if !Pending.Length
        return
    text := ""
    for s in Pending
        text .= s " "
    FileAppend "`r`n`r`n[" FormatTime(, "HH:mm") "] " RTrim(text), OutFile, "UTF-8"
    Pending := []
}

; ---------- Text handling ----------

Sentences(text) {
    ; Don't split after these abbreviations or single capital initials
    static noSplit := "(?<!\bMr|\bMrs|\bMs|\bDr|\bProf|\bSt|\bJr|\bSr|\bvs|\betc|\be\.g|\bi\.e|\ba\.m|\bp\.m|\b[A-Z])"
    text := Trim(RegExReplace(text, "\s+", " "))
    return StrSplit(RegExReplace(text, noSplit "([.?!])\s+", "$1`n"), "`n")
}

NewLines(lines, holdBack := 0) {
    global LastLine
    stop := lines.Length - holdBack            ; newest sentences may still be edited
    start := -1
    if (LastLine != "") {
        last := Key(LastLine)
        loop lines.Length {                    ; find the last sentence already saved (search all text)
            i := lines.Length - A_Index + 1
            if (Key(lines[i]) == last) {        ; still matches if its ending was edited
                start := i
                break
            }
        }
    }
    anchored := (start >= 0)
    if !anchored
        start := Max(0, stop - 20)             ; lost our place: only look at the newest 20 sentences
    out := []
    loop stop - start {
        s := lines[start + A_Index]
        if (s != "" && (anchored || !Seen(Key(s))))
            out.Push(s)
    }
    return out
}

Key(s) {                                       ; first 60 letters/digits, ignoring case and punctuation
    return SubStr(RegExReplace(StrLower(s), "[^\w ]"), 1, 60)
}

Seen(k) {                                      ; was this among the last 20 saved sentences?
    for r in Recent
        if (r == k)
            return true
    return false
}

Remember(k) {                                  ; keep only the last 20
    Recent.Push(k)
    if (Recent.Length > 20)
        Recent.RemoveAt(1)
}

Prime() {                                   ; mark what's already on screen as seen
    global LastLine, LastText, Recent, Pending
    LastLine := "", LastText := "", Recent := [], Pending := []
    try LastText := GetCaptionText()
    catch
        return
    lines := Sentences(LastText)
    lines.Pop()
    for s in lines
        Remember(Key(s))
    LastLine := lines.Length ? lines[lines.Length] : ""
}

; ---------- UI Automation (built in, replaces UIA.ahk) ----------

MakeTextCondition() {                       ; "ControlType = Text"
    v := Buffer(24, 0)
    NumPut("ushort", 3, v, 0)               ; VT_I4
    NumPut("int", 50020, v, 8)              ; Text
    cond := 0
    if (A_PtrSize = 8)
        ComCall(23, UIA, "int", 30003, "ptr", v, "ptr*", &cond)
    else
        ComCall(23, UIA, "int", 30003, "int64", NumGet(v, 0, "int64"), "int64", NumGet(v, 8, "int64"), "ptr*", &cond)
    return cond
}

GetCaptionText() {
    hwnd := WinExist("ahk_exe LiveCaptions.exe")
    if !hwnd
        throw Error("Live Captions not running")
    root := 0, el := 0, bstr := 0
    try {
        ComCall(6, UIA, "ptr", hwnd, "ptr*", &root)                  ; ElementFromHandle
        ComCall(5, root, "int", 4, "ptr", TextCond, "ptr*", &el)    ; FindFirst text, descendants
        if !el
            throw Error("Caption text not found")
        ComCall(23, el, "ptr*", &bstr)                              ; CurrentName
        return bstr ? StrGet(bstr, "UTF-16") : ""
    } finally {
        if bstr
            DllCall("OleAut32\SysFreeString", "ptr", bstr)
        if el
            ObjRelease(el)
        if root
            ObjRelease(root)
    }
}

; ---------- Feedback ----------

Notify(msg) {
    ToolTip msg
    SetTimer () => ToolTip(), -3000
}

PlaySound(wav, beepFreq) {                  ; Windows sound, or a beep if the file is missing
    if !Sounds
        return
    path := A_WinDir "\Media\" wav
    if FileExist(path) {
        try SoundPlay path
    } else {
        SoundBeep beepFreq, 150
    }
}

ToggleSounds(*) {
    global Sounds := !Sounds
    A_TrayMenu.ToggleCheck("Sounds")
}