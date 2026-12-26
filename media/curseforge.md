# CurseForge page

The text and settings for the addon's CurseForge page. `logo.png` is its picture.

- **Name:** KleptoMarket
- **Summary:** Shows when newer auction house prices are ready for WoW Forever, and loads them with one click.
- **Class:** Addons
- **Main category:** Auction & Economy
- **License:** All Rights Reserved
- **Supported version:** WoW Forever 1.60.1

## Description

KleptoMarket brings auction house deals and prices from the KleptoMarket Windows app into WoW Forever.

**This addon needs the KleptoMarket app, and the app needs access to a private KleptoMarket server. Without them, the addon has nothing to show.**

### What it does

It adds one button above the auction house window:

- When your prices are up to date, the button shows how old they are.
- When newer prices are probably ready, it turns gold. Click it to load them.

The game reads new prices only when its interface loads, so clicking the button reloads the interface. That takes a few seconds and closes the auction house. The addon never reloads by itself.

### Where prices come from

The app saves the newest prices in your WoW folder after each hourly update. The addon reads that file and doesn't buy, sell or post anything.

The source code is at https://github.com/dfsf5263/klepto-market-addon.

KleptoMarket is not connected to or endorsed by Blizzard Entertainment.
