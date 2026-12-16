# IP TV
Forget those satellite dishes from the 80s, play thousands of streaming tv channels from around the world on your computer, working on Windows, Mac OS and Linux (Unix). Free!

# IPTV Player Installation and Usage

This covers both the PowerShell and Bash IPTV player scripts. Both use VLC or MPV to play a selected channel from all over the world.

Playlist used in the examples:

The IPTV-Org playlist is a community-maintained directory of publicly listed streams. Individual streams may be unavailable, region restricted, or removed. Use streams only where you have the right to access them.
Requirements
- VLC media player
- fzf for the interactive channel picker
- Internet access to download the playlist and play streams

# Windows
1. Install VLC and fzf
Install VLC from videolan.org. The PowerShell script’s default path is:
C:\Program Files\VideoLAN\VLC\vlc.exe

If VLC is installed elsewhere, update $VLC_PATH near the top of the script.

Install fzf using winget:
winget install --id junegunn.fzf

Open a new PowerShell window after installation and confirm that fzf is available:
fzf --version

2. Save the script
Save the PowerShell version as iptv.ps1, for example in C:\Users\<your-user>\Scripts\iptv.ps1.

Run it from PowerShell. If your execution policy prevents running a local script, you can allow it for this process only:
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass

3. Configure the playlist
Run the script once with the playlist URL:
& "$HOME\Scripts\iptv.ps1" "https://iptv-org.github.io/iptv/index.m3u"

It downloads the playlist and saves valid channel entries under:
$HOME\.config\iptv\

4. Select and play a channel
Run the script without an argument:
& "$HOME\Scripts\iptv.ps1"

Type part of a channel name to filter the list, select one, and press Enter. Press Esc to quit the picker. The script refreshes the channel list when it is more than one day old.

# macOS or Linux
1. Install VLC and fzf
On macOS with Homebrew:
brew install fzf
if you don't already have vlc installed, 
brew install --cask vlc
you may need to export the path.
export VLC_PATH="$HOME/Applications/VLC.app/Contents/MacOS/VLC"



On Ubuntu or Debian:
sudo apt update
sudo apt install vlc fzf curl

On other Linux distributions, install VLC, fzf, and curl with that distribution’s package manager.

Confirm fzf is available:
fzf --version

2. Save the script
Save the Bash version as iptv (or iptv.sh). Make it executable:
chmod +x iptv

If VLC is not on your PATH, set VLC_PATH to the VLC executable. For example, on macOS:
export VLC_PATH="/Applications/VLC.app/Contents/MacOS/VLC"

3. Configure the playlist
Run the script once with the playlist URL:
./iptv 'https://iptv-org.github.io/iptv/index.m3u'

It downloads the playlist and saves valid channel entries under:
~/.config/iptv/

4. Select and play a channel
Run the script without an argument:
./iptv

Type part of a channel name to filter the list, select one, and press Enter. Press Esc to quit the picker. The script refreshes the channel list when it is more than one day old.
Updating to a different playlist
Pass a new playlist URL as the first argument to either script. This replaces the saved URL and downloads the new channel list.

PowerShell:
& "$HOME\Scripts\iptv.ps1" "https://example.com/playlist.m3u"

Bash:
./iptv 'https://example.com/playlist.m3u'

## Troubleshooting
fzf is not found
Install fzf, open a new terminal window, and check that fzf --version works. If it does not, ensure the directory containing fzf is on your PATH.
VLC is not found
On Windows, check $VLC_PATH in the PowerShell script. On macOS or Linux, confirm that vlc is on PATH, or set VLC_PATH to the full executable path before running the Bash script.
A channel does not play
The playlist is a directory of independently hosted streams. A listed stream may be offline, blocked in your region, or incompatible with the player. Try another channel; refreshing the playlist may also remove stale entries.
No valid channels were found
Check your internet connection and confirm the playlist URL is reachable. You can open the URL in a browser to check whether it returns an M3U playlist.

https://iptv-org.github.io/iptv/index.m3u
https://iptv-org.github.io/iptv/index.m3u
