<p align="center">
  <img src="docs/images/witty.png" width="180" height="180" alt="Witty app icon">
</p>

<h1 align="center">Witty</h1>

<p align="center">
  Interactive lock screen widgets for macOS. Pick from 34 built-in widgets or <a href="docs/custom-widgets.md">build your own</a>.
</p>

![Witty lock screen preview with six widgets and Miso the pixel cat over a green and black wallpaper](docs/images/preview.png)

![Orbit, Swell, Breeze, Afterglow and Pressing animating and responding to clicks](docs/images/starters.gif)

## Install

Requires macOS 14+ and Apple’s Command Line Tools (`xcode-select --install`).

**With a coding agent** · [Install guide](agent-install.md)

```text
Install Witty from https://github.com/butter-computer/witty using agent-install.md. Keep my Mac unlocked.
```

**In Terminal**

```sh
git clone https://github.com/butter-computer/witty.git
cd witty
./install.sh
```

## Update

Open **Witty → … → Check for Updates…** in the menu bar, then choose **Update & Restart**. Your layout and widgets stay in place.

On versions before 1.13, [update once with an agent](agent-install.md#update-witty) or run `git pull --ff-only && ./install.sh` from your Witty folder on `main`.

## Get started

Open Witty in the menu bar. Pin widgets in **View Catalogue**, arrange them in **Edit Layout**, then choose **… → Try Widgets for 10 Seconds** to preview without locking.

![Witty’s layout editor showing Liquid Glass widgets, Miso and the Fade on unlock switch](docs/images/layout.png)

Anyone at your Mac can see your widgets. Turn off **Lock screen clicks** to disable interactions.

[User guide](docs/guide.md) · [Widget data sources](docs/guide.md#widgets-and-data) · [Development](docs/development.md)
