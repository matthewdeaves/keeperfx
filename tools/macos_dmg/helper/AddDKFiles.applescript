-- "Add Dungeon Keeper Files.app": asks for the user's Dungeon Keeper folder and
-- copies the files KeeperFX needs into the KeeperFX folder this app sits in.
-- Run by the app's launcher as: osascript AddDKFiles.applescript <path of the .app>
on run argv
	set appPath to item 1 of argv
	if appPath contains "/AppTranslocation/" then
		display dialog "Drag the whole KeeperFX folder out of the disk image (for example into Applications), then open this helper from there." buttons {"OK"} default button 1 with icon caution with title "Add Dungeon Keeper Files"
		return
	end if
	set gameDir to do shell script "dirname " & quoted form of appPath
	try
		set src to choose folder with prompt "Choose the folder that has your Dungeon Keeper files (for GOG: the mounted CD image)."
	on error number -128
		return
	end try
	set helper to appPath & "/Contents/Resources/add-dk-files.sh"
	set out to do shell script "/bin/bash " & quoted form of helper & " " & quoted form of gameDir & " " & quoted form of (POSIX path of src) & " 2>&1"
	display dialog out buttons {"OK"} default button 1 with title "Add Dungeon Keeper Files"
end run
