# Playing Tindahan Nights together online

> **Version 1.0 plays on one network only** (the same Wi-Fi or a phone hotspot, see [ANDROID.md](ANDROID.md),
> "Playing together"). The invite code and Tailscale steps below are for a later version, when online play
> is turned back on (`Net.LAN_ONLY` in `game/autoload/net.gd`).

This guide gets both laptops talking to each other so you can play together from two different homes. It takes about 15 minutes the first time. After that, you only open the game.

**What you need**

- Two Windows 10 or Windows 11 laptops with internet.
- The game folder (`TindahanNights.exe`) on both laptops.
- A free program called **Tailscale** on both laptops. Tailscale makes a small private network just for your two laptops, as if they were sitting in the same room. It is free for personal use (up to 6 people, no device limit).

**Words used below**

- **Host:** the person who starts the game. The other person joins them.
- **Address:** a number like `100.101.102.103`. Each laptop gets its own one from Tailscale. It always starts with `100.`.

---

## Try this first: the invite code (no setup)

The game can open itself to the internet through your home router.

1. The host clicks **Host a game**. Under **PLAY ONLINE** the screen asks the router, then shows an **Invite code** like `K7QM-2D9X-4HRT-0BCA` with a **Copy** button.
2. Send that code to your partner (chat, text).
3. Your partner clicks **Join partner**, pastes the code and clicks **Join**.

The code changes every time you open the Host screen, so always send a fresh one. Only someone with the code can join from outside your home.

If the Host screen shows a message instead of a code:

- **"Your internet provider shares one address with other homes"**: your provider (often Globe, Converge, some PLDT plans) puts many homes behind one internet address, and nobody outside can reach you directly. Use Tailscale (Part 1 below). It works through this.
- **"Your router did not answer"**: UPnP is turned off in the router settings. Turn it on (look for "UPnP" in the router's admin page) and open the Host screen again, or use Tailscale.
- **"Your router would not open the game by itself"**: forward UDP port 7777 to this PC in the router settings and send the code, or use Tailscale.

Same Wi-Fi still works as before: type the address shown under **YOUR ADDRESS**.

---

## Part 1 — One-time setup

### Step 1. He makes a Tailscale account and installs it (his laptop)

1. Open <https://tailscale.com/download/windows> and download the Windows installer.
2. Run it. Click **Yes** if Windows asks for permission.
3. A small Tailscale icon appears near the clock (bottom right). If you cannot see it, click the little **^** arrow next to the clock.
4. Right-click the icon and choose **Log in**. A browser page opens.
5. Sign in with Google, Microsoft, Apple or GitHub, whichever you like. This creates your free private network (Tailscale calls it a "tailnet").

### Step 2. He invites her (his laptop)

1. Open the Tailscale admin page: <https://login.tailscale.com/admin/users>.
2. Click **Invite external users**.
3. Either type her email address and click **Invite**, or open the **Copy invite link** tab, click **Generate & copy invite link**, and send her the link in a chat.
4. Leave the role as **Member**.

The invite link works once and expires after 30 days if nobody uses it.

> Why an invite and not "share a device"? Sharing one device only lets traffic start from one side. With an invite, both laptops are in the same network, so either of you can host. It is still free.

### Step 3. She accepts and installs Tailscale (her laptop)

1. Open the invite email or link.
2. Sign in with any account you like (Google is easiest). Remember which one you used.
3. Download and run the installer from <https://tailscale.com/download/windows>.
4. Right-click the Tailscale icon near the clock, choose **Log in**, and sign in with **the same account as in step 2**.
5. If a page asks which network to join, choose **his** network (the one the invite was for).

### Step 4. Check that you can see each other

Right-click the Tailscale icon on either laptop. You should see the other laptop listed under the network devices. If you see it, the hard part is done.

---

## Part 2 — Every time you play

### Who hosts?

Either of you can host. Pick the laptop that is plugged in and has the better internet. If one way does not work, swap: the other person hosts.

### The host

1. Make sure Tailscale is running (the icon near the clock is there and says connected).
2. Open `TindahanNights.exe`.
3. At the bottom of the main menu you will see **Your address: 100.x.y.z**. That is the number your partner needs.
4. Click **Host a game**. The top of the screen now says **Hosting. Partner joins with: ...** and repeats your address.
5. Send your partner that address (chat, text, or just read it out on a call).

### The partner who joins

1. Make sure Tailscale is running.
2. Open `TindahanNights.exe`.
3. Click the box that says **Partner's address** and type the host's address, for example `100.101.102.103`.
4. Click **Join partner** (or press Enter).
5. You should see **Connected to partner** within a few seconds.

You can also type the host's Tailscale name instead of the number, for example `his-laptop.tail1234.ts.net`. You find that name in the Tailscale admin page under **Machines**. The number is usually simpler.

### The Windows Firewall window (first time only)

The first time you host or join, Windows may show a window saying **"Windows Defender Firewall has blocked some features of this app"**.

1. Tick **Private networks**.
2. You can leave **Public networks** unticked. Tailscale counts as a private network.
3. Click **Allow access**.

If you clicked **Cancel** by mistake, see "Firewall blocked" in the table below. If you move the game to a different folder or get a new version, Windows may ask again. That is normal.

---

## Troubleshooting

| What you see | What to try |
| --- | --- |
| **"Could not reach host (timed out)"** | 1. Is the host's game showing "Hosting..."? The host must click **Host a game** first. 2. Is Tailscale on and connected on **both** laptops? 3. Did you type the address exactly? It starts with `100.` 4. Try the `tailscale ping` test below. |
| **"Could not reach host"** | Same checks as above. The host's game may have closed, or the address has a typo. Check the number with the host and try again. |
| **"Could not start connection"** | The game could not find that name. If you typed a name like `his-laptop.tail1234.ts.net`, check the spelling, or use the `100.` number instead. |
| **"Could not host (port 7777 busy?)"** | The game is probably already open twice on this laptop. Close all copies and open it once. Restarting the laptop also fixes it. |
| **Can't see the other laptop in Tailscale** | The joining person probably signed in with a different account, or into her own network instead of his. Right-click the icon, **Log out**, then **Log in** again with the invited account and choose his network. |
| **Firewall blocked** (ping works, game does not) | On the **host's** laptop: open Start, type **Allow an app through Windows Firewall**, open it, click **Change settings**, find **TindahanNights** (there may be two entries), and tick **Private** on all of them. Click **OK**. If it is not in the list, click **Allow another app...**, pick `TindahanNights.exe`, and tick **Private**. Other antivirus programs (Norton, Avast, Bitdefender, etc.) have their own firewall; allow the game there too. |
| **Laggy or jumpy** | Run `tailscale ping` (below). If it says **via DERP**, the connection goes through a relay server and is slower. Try: host on the other laptop, use a wired connection or sit closer to the Wi-Fi router, close downloads and video streams, or restart Tailscale on both sides. |
| **Worked yesterday, not today** | Make sure Tailscale is still logged in on both laptops (sometimes Windows updates restart it). Right-click the icon and check it says connected. |
| **Address in the menu does not start with 100.** | Tailscale is not running on that laptop. Start Tailscale, then close and reopen the game. |

### The `tailscale ping` test

This checks whether the two laptops can reach each other at all, without the game.

1. On the joining laptop, open Start, type **cmd**, and open **Command Prompt**.
2. Type this, using the host's address, and press Enter:

   ```
   tailscale ping 100.101.102.103
   ```

3. What the answer means:
   - `pong from ... via 203.0.113.5:41641 in 25ms` — a **direct** connection. Great for playing.
   - `pong from ... via DERP(sin) in 80ms` — works, but through a relay. Playable, maybe a little laggy. It often turns direct after a few tries.
   - `timed out` or no pong — Tailscale itself is not connected. Check both laptops are logged in to the **same** network.

If ping works but the game still cannot connect, it is almost always the firewall on the host's laptop (see the table).

If Windows says `'tailscale' is not recognized`, use the full path instead:

```
"C:\Program Files\Tailscale\tailscale.exe" ping 100.101.102.103
```

Other handy commands: `tailscale ip -4` shows your own address, and `tailscale status` lists both laptops and whether the link is `direct` or `relay`.

---

## For him: test it secretly first

You want to know it works before Christmas, without spoiling the gift.

1. **Test the game across two networks yourself.** Put the game on a second computer (an old laptop, a friend's PC). Connect that computer to your phone's hotspot so it is on a different network, like her home. Install Tailscale on it with your own account. Host on one, join from the other. This tests the game, the firewall prompts, and lag.
2. **Get her laptop on your network early.** Ask her to install Tailscale "to help me test something for a project" and send her the invite (Part 1, steps 2 and 3). Nothing about the game shows up on her side.
3. **Check the path to her laptop quietly.** When her laptop is on, run `tailscale ping <her address>` from your laptop. Her address is in the Tailscale admin page under **Machines**. A `pong` (best of all, a direct one) means Christmas day will work.
4. On the day, send her only the game folder and the "Every time you play" part of this guide. You host the first time, so she only types your address.

---

## Fallback: Radmin VPN

If Tailscale will not work on one laptop (for example a work laptop that blocks it), Radmin VPN does the same job. It is free, has no ads, and was still being updated in 2025.

1. Both of you download it from <https://www.radmin-vpn.com/> and install it.
2. **The host** clicks **Create network**, picks a network name and password, and clicks **Create**.
3. **The partner** clicks **Join network**, types the same name and password, and clicks **Join**.
4. Radmin VPN gives each laptop an address starting with `26.`. You see it next to each name in the Radmin window.
5. The host clicks **Host a game**. The partner types the host's `26.` address in the game and clicks **Join partner**.

The game menu shows the Tailscale address first. When you use Radmin, use the `26.` address from the Radmin window instead. If the Windows Firewall window appears, allow the game. If joining still fails, Windows may have marked the Radmin network as **Public**: in "Allow an app through Windows Firewall", also tick **Public** for TindahanNights, or turn Radmin off and go back to Tailscale when you can.
