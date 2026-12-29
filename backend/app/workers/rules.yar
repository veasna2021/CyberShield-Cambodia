/* Defensive triage rules written for CyberShield. They flag traits, not specific malware families. */

rule Office_AutoRun_Macro {
    meta: weight = 60
    strings:
        $a1 = "AutoOpen" nocase
        $a2 = "Document_Open" nocase
        $a3 = "Workbook_Open" nocase
        $b1 = "WScript.Shell" nocase
        $b2 = "URLDownloadToFile" nocase
        $b3 = "powershell" nocase
    condition: any of ($a*) and any of ($b*)
}

rule Script_Download_And_Run {
    meta: weight = 65
    strings:
        $d1 = "DownloadString" nocase
        $d2 = "DownloadFile" nocase
        $d3 = "Invoke-WebRequest" nocase
        $e1 = "Invoke-Expression" nocase
        $e2 = "IEX(" nocase
        $e3 = "Start-Process" nocase
        $e4 = "-EncodedCommand" nocase
    condition: filesize < 5MB and any of ($d*) and any of ($e*)
}

rule Html_Credential_Form_Smuggling {
    meta: weight = 55
    strings:
        $p = "type=\"password\"" nocase
        $b = "atob(" nocase
        $s = "api.telegram.org/bot" nocase
    condition: filesize < 5MB and $p and ($b or $s)
}

rule Dex_Overlay_Sms_Stealer_Traits {
    meta: weight = 70
    strings:
        $dex = { 64 65 78 0A 30 33 }
        $s1 = "SmsManager"
        $s2 = "getMessageBody"
        $a1 = "AccessibilityNodeInfo"
        $a2 = "TYPE_APPLICATION_OVERLAY"
        $n1 = "api.telegram.org/bot"
    condition: $dex at 0 and 1 of ($s*) and ($a1 or $a2) and ($n1 or $a1)
}

rule Embedded_Executable_In_Document {
    meta: weight = 60
    strings:
        $pdf = "%PDF-"
        $mz = "This program cannot be run in DOS mode"
    condition: $pdf in (0..1024) and $mz
}
