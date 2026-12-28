Inter 4.0, the font of the interface: https://github.com/rsms/inter

The files hold the Latin, Greek and Cyrillic glyphs only, other scripts use the
fonts of the system. They were made from the static OTF files of the release:

    pyftsubset Inter-Regular.otf --unicodes=U+0000-024F,U+0259,U+02B0-02FF,U+0300-036F,U+0370-03FF,U+0400-052F,U+1E00-1EFF,U+1F00-1FFF,U+2000-206F,U+2070-209F,U+20A0-20CF,U+2100-214F,U+2190-2193,U+2212,U+2215,U+221E,U+2248,U+2260,U+2264,U+2265,U+25CF,U+FB01,U+FB02,U+FFFD --layout-features=kern,mark,mkmk,ccmp,locl,calt,tnum,case,zero --name-IDs='*' --name-languages='*' --notdef-outline

The license is in OFL.txt.
