STAR WARS: WILD SPACE

Play alone: start StarWarsWildSpace.exe. Keep StarWarsWildSpace.pck in the same folder.
Your heroes and settings are in %APPDATA%\Godot\app_userdata. An update or uninstalling keeps them.


PLAY TOGETHER

1. One of you starts the server program (Star-Wars-Wild-Space-...-Server.exe, a separate download on
   https://github.com/KollTom/star-wars-wild-space/releases). A small window shows the addresses to type in.
   Leave it open while you play. Closing it stops the server.
2. If Windows asks about the firewall, allow it. Tick private networks (and public ones if your
   Wi-Fi is set to "public").
3. In the game: Co-op Holonet. Enter a callsign, a passkey and the server address, then Sign in.
   A new callsign is registered automatically. Use a passkey that you use nowhere else.
4. The first player creates a room and gives the 6 characters to the others. They join with them.

Which address to type in:

  On the PC where the server runs      leave it empty (or 127.0.0.1)
  Another PC in the same home network  the "home network" address from the server window
  A friend somewhere else              your public address, see below

Everyone needs the same version of the game as the server. The game remembers the address.


A FRIEND SOMEWHERE ELSE

1. Open your router's page and find "port forwarding" (also called "port sharing").
   Forward port 7777, type UDP, to the home network address of the server PC.
2. Search the web for "what is my ip" on the server PC. Give that address only to people you trust.
   It can change, so check it again next time.
3. Your friend types that address in. You keep using 127.0.0.1 or your home network address.

If it still fails, your internet provider may share one public address between several homes. Port
forwarding can't work then. A private network program such as Tailscale on both PCs solves it: your
friend types in the address it shows for the server PC.

Remove the forwarding in the router when you no longer need it.


VOICE CHAT

If nobody hears you: in Windows open Settings, Privacy & security, Microphone. Turn on "Microphone access"
and "Let desktop apps access your microphone". The game uses the microphone that Windows has as default.


IF IT DOES NOT CONNECT

  "Connection failed"           Is the server window open? Is the address right? Did the firewall block it?
  "Protocol version mismatch"   Game and server are different versions. Use both from the same release.
  "Port 7777 is already in use" Another server window is still open. Close it first.
