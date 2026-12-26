# KleptoMarket addon

A WoW Forever addon that brings the deals and prices from the [KleptoMarket app](https://github.com/dfsf5263/klepto-market-app) into the game. Without the app, it has nothing to show.

It adds one button above the auction house window:

- **"Prices from 7:15 PM"**: the prices are up to date.
- **"New prices available: click to refresh"** in gold: an hourly update has probably come out since they were loaded.

The game only reads new data when the interface loads, so clicking the button reloads it. That takes a few seconds and closes the auction house. It never reloads by itself.

## Install

In the KleptoMarket app, open **Settings** and press **Install the addon**. The app then keeps it updated, unless you turn that off.

To do it by hand, unpack `KleptoMarket.zip` from the [newest release](https://github.com/dfsf5263/klepto-market-addon/releases/latest) into `World of Warcraft\_forever_\Interface\AddOns`.

## How it talks to the app

- The app writes a second small addon, `KleptoMarket_Data`, after each update. It isn't part of the download, so updating this addon never removes your prices. `samples/Data.lua` shows what is in it.
- The game saves `KleptoMarketDB` on a reload or logout, and the app reads that file.

## Test

```
lua5.1 tests/run.lua
```

KleptoMarket is not connected to or endorsed by Blizzard Entertainment.
