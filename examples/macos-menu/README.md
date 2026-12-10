# Fugleramme on a Mac

The collage as your desktop picture, drawn from birds heard at public [BirdWeather](https://app.birdweather.com) stations. Each display gets a page in its own shape, so an ultrawide monitor and a laptop screen both fill edge to edge, and a small bird in the menu bar switches between stations.

Everything runs on your Mac: the frame in Docker, and a small menu bar app that keeps the desktop picture up to date. No microphone or Raspberry Pi is needed.

## Before you start

- **Docker Desktop**: install it from [docker.com](https://www.docker.com/products/docker-desktop/) and open it once. In its settings, turn on **Start Docker Desktop when you sign in to your computer**, since the desktop picture only updates while Docker Desktop is running.
- **Apple's command line tools**: run `xcode-select --install` in Terminal and follow the prompts. They bring `git` and build the menu bar app.
- About 1.1 GB of disk for the frame's Docker image.

## Set it up

In Terminal:

```bash
curl -fsSL https://raw.githubusercontent.com/patrickcanny/fugleramme/main/setup-mac.sh | sh
```

It downloads the code to `~/fugleramme`, builds and starts the frame (the first build takes a few minutes), and adds the bird to the menu bar. When it finishes, the desktop picture is a collage within a few seconds.

The first station is Evergreen, Colorado. To start with another one, put its BirdWeather ID in front of `sh`:

```bash
curl -fsSL https://raw.githubusercontent.com/patrickcanny/fugleramme/main/setup-mac.sh | STATION=31086 sh
```

## Pick a station

- **From the menu bar**: click the bird and pick a station. The desktop follows a few seconds later, once the new birds are in.
- **Near you**: open [localhost:8765/admin](http://localhost:8765/admin), go to the **Detector** tab, press **Find stations…**, type a place and **Add** the nearest ones. Up to five stations show on one page together. Remove the ones you don't want and press **Save**.
- **Any station by ID**: in Terminal, `birds 31086`, or `birds 31086,25750` for two on one page. `birds tahoe` shows the first menu entry with "tahoe" in its name, and `birds` on its own lists the menu. The ID is the number at the end of a station's page, `app.birdweather.com/stations/<ID>`. If Terminal says `birds` is not found, add `~/.local/bin` to your `PATH`.

The station you pick last is kept, through restarts and updates.

## Choose the menu's stations

The menu starts with five stations around the world. To change them, open the **Detector** tab on [the admin page](http://localhost:8765/admin) and scroll to **Menu bar stations**:

- Each row is a name and the station IDs it shows, up to five for one page of several stations.
- **+ Add to menu** adds a row; × removes one.
- In **Find stations…**, **Add to menu** beside a station adds it with its name, ready to rename.
- Press **Save**. The menu shows the new list the next time you open it.

## Update or remove

Run the setup line again to update: it downloads the newest code and rebuilds the frame, and keeps your station and settings.

To take it all off:

```bash
sh ~/fugleramme/setup-mac.sh --remove
```

Your settings stay in Docker until you also run `docker volume rm fugleramme`. The desktop keeps its last picture until you choose another.

## Good to know

- The admin page at [localhost:8765/admin](http://localhost:8765/admin) has every setting: names and their language, how many birds, how far back to look, the typeface. The desktop picture follows what you save there.
- Leave **Require sign-in for the admin page** off. The menu bar app asks the admin page for the picture in each display's shape, so a password stops the desktop picture from updating.
- The newest five pictures stay in `~/Pictures/Fugleramme`. To use them as a screen saver, choose **Photos** in System Settings > Screen Saver and pick that folder under **Options**.

## When something is off

- **The menu says "Frame not reachable"**: Docker Desktop is not running. Open it, and the menu and the picture come back on their own.
- **The setup stops with "port is already allocated"**: something else on your Mac uses port 8765. The frame, the menu and `birds` all expect that port, so free it and run the setup again.
- **The desktop picture stopped changing**: check that sign-in is off on the admin page, and that the menu lists stations. A station that hears few birds can keep the same page for hours.
- **Anything else**: `docker logs fugleramme` shows what the frame is doing.

## What is in this folder

| File | What it does |
| --- | --- |
| `install.sh` | Builds the menu bar app into `~/Applications/Birds.app`, starts it at login, and links `birds` into `~/.local/bin`. `setup-mac.sh` runs it. |
| `birds` | Lists the menu's stations, kept with the frame's settings, and switches the frame between them. |
| `Birds.swift` | The menu: lists and switches stations through `birds`. Its list is edited on the admin page. |
| `Wallpaper.swift` | Sets each display's desktop picture in that display's shape, and redraws it when the birds or the displays change. |
| `main.swift`, `Info.plist` | Start the app without a Dock icon. |
| `check.swift` | A quick check of the station list and the shape picked for common displays. How to run it is at its top. |
