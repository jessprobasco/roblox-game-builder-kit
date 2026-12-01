# Roblox Game Builder Kit

Build a Roblox game by talking to Claude. You describe the game. Claude writes the code, puts it into Roblox Studio, plays it, reads the errors and fixes them.

Two kids used this kit to build and publish a tower defense game called Mini Army TD in about an hour. They wrote no code. That game is included here as a worked example.

This page is written for parents and kids, not for programmers. You do not need to know how to code. You do need to be OK with installing two apps and typing a few commands.

## What is in the kit

| Part | What it does |
|---|---|
| Skills | Short commands you type to Claude, like `/roblox-new-game`. Each one is a checklist Claude follows. |
| Helpers | Five small Claude helpers. One builds, one tests, one writes code, one reviews code, one keeps notes. |
| Game template | The starting files for every new game. |
| Tools | Small programs that turn your game files into a file Roblox Studio can open. |
| Worked example | Mini Army TD, the finished game the kids made. |
| Lessons | A list of problems we hit and how we fixed them. |

## What you need

1. **A computer.** The kit was built and tested on a Mac. See "Honest limits" for Windows.
2. **Roblox Studio.** It is free. You need a Roblox account to sign in.
3. **Claude Code** on the Claude Pro plan. Pro costs $20 a month.
4. **The Roblox Studio MCP server.** This is the bridge that lets Claude work inside Studio. It comes with Roblox Studio. You only have to turn it on.
5. **Python 3.** Most Macs have it or will offer to install it. Not sure? Skip ahead. Claude can check for you in step 6.

For parents: the bridge lets Claude read and change whatever game is open in Studio. Keep only your own game open while you work. The kit tells Claude to ask before it saves a place, adds items to your Roblox account or sends anything to Roblox. Claude never publishes a game. Only you can do that.

## Setup, step by step

Plan on about 20 minutes the first time.

**1. Install Roblox Studio.** Get it from [create.roblox.com](https://create.roblox.com). Open it and sign in. The first time Studio opens, it may ask to use your microphone. "Don't Allow" is fine. The kit does not need it.

**2. Install Claude Code.** Get it from [claude.com/claude-code](https://claude.com/claude-code). Sign in with the account that has the Pro plan. If you install it from the Terminal app, read the last lines it prints. On many Macs it asks you to run one more line so the `claude` command works. Copy that line, paste it into Terminal and press Return. If you skip it, Terminal will say `command not found: claude` later.

**3. Get this kit.** On this page, click the green **Code** button, then **Download ZIP**. Unzip it. Put the folder somewhere easy to find, like your Documents folder.

**4. Turn on the bridge in Studio.** Open any game in Studio (the Mini Army TD example works, see the end of this page). At the bottom right of the Studio window it says **MCP off**. Click it. A settings window opens on **MCP Servers**. Turn on **Enable Studio as MCP server**. The bottom right now says **MCP Ready**. If you don't see "MCP off", open **Assistant**, click the **...** menu, then **Manage MCP Servers**.

For parents: when you turn the bridge on, a second switch under **Data access** may turn on with it. That one shares your prompts with Roblox to improve Studio. The kit does not need it. You can turn it off.

**5. Connect Claude Code to the bridge.** Pick one way.

- The easy way: in Studio, go to **Assistant Settings**, then **MCP Servers**, then **Quick connect**, and turn on **Claude Code**. If Claude Code is not in the list, restart Studio.
- The manual way (Mac): open the Terminal app and run this line.

```bash
claude mcp add --scope user Roblox_Studio -- /Applications/RobloxStudio.app/Contents/MacOS/StudioMCP
```

To check that it worked, run this. You should see `Roblox_Studio` with the word Connected.

```bash
claude mcp list
```

**6. Start a new Claude Code session in the kit folder.** Open Claude Code and choose the kit folder as your project. Keep Roblox Studio open. The first time, Claude asks if you trust this folder. It warns that the folder lets Claude use the Studio bridge and run a small check script without asking each time. That is how the kit is meant to work. Say yes, or the kit's commands will not load. This step matters: Claude only finds the bridge when a session starts. If you turned the bridge on after you opened Claude, close the session and start a new one.

Then type this to Claude:

> Check that you can see Roblox Studio, and that python3 works on this computer. Tell me what is missing.

**7. Optional: the extra tools.** The kit can also use Rojo (sends your changes into Studio as you go) and selene (finds code mistakes before you test). You can skip these on day one. The kit builds games without them. When you want them, ask Claude: "Help me install Rokit and the tools in rokit.toml." The first time, Claude will ask for your OK before it runs each new kind of command. That is normal. Then quit Studio and open your game again. A Rojo box may pop up asking to connect. Click **Connect**, then **Accept**. If no box shows up, use **Plugins**, **Rojo**, **Connect**.

## Your first game in an hour

Type the commands in this order. Words in `<angle brackets>` are for you to fill in.

**1. Start a new game.**

```
/roblox-new-game
```

Claude asks what you want to make. Say it in plain words. For example: "An obby where the floor is lava and you collect coins to unlock new trails." Claude picks a short name for the folder, like `LavaObby`, and builds the first version.

**2. Open it in Studio.** Claude tells you where the game file is. It ends in `.rbxlx`. In Studio, choose **File**, then **Open from File**, and pick it.

**3. Test it.**

```
/roblox-playtest <Name>
```

Claude presses Play, checks the game and reads the error log. It tells you what passed and what broke, and it fixes what it can.

**4. Make it yours.**

```
/work-on <Name>
```

Now talk. "Make the coins bigger." "Add a boss on the last level." "The jump feels too floaty." Play the game yourself and tell Claude what feels wrong. This back and forth is where most of the hour goes, and it is the fun part.

**5. Check it before you publish.**

```
/roblox-release-check <Name>
```

Claude goes through a checklist: test cheats removed, no copied characters or brands, saving is safe, one last clean test.

**6. Publish it.** You do this, not Claude. See "How to publish" below.

**7. Save your work.**

```
/session-wrap-up
```

Run this every time you stop for the day. Claude writes down what changed and what it learned, so next time you can type `/work-on <Name>` and pick up where you left off.

Two more commands are handy later. `/games` lists every game in the folder. `/release-game <Name>` stamps a new version number on a game once a batch of changes is tested.

## How the playtest loop works

This loop is the heart of the kit. It runs every time you ask for a change.

1. **Claude changes the game files.** Your game lives in the `games/<Name>/src` folder as plain text files. Those files are the real game.
2. **Claude builds.** A tool turns the files into a game file that Studio can open.
3. **Claude gets it into Studio.** You reopen the game file. If you set up Rojo, changes show up in Studio without reopening.
4. **Claude presses Play.** It does this through the bridge, not by clicking on your screen.
5. **Claude checks the game from the inside.** It can give itself test money, skip ahead, read the score and take a picture of the screen.
6. **Claude reads the error log.** Any red error counts as a fail.
7. **Claude stops the game and reports.** You get a list of what passed and what failed, with proof.
8. **You play and react.** Claude can tell if the game runs. Only you can tell if it is fun.

One rule to remember: do not make changes by hand inside Studio. They are not saved to the game files, and the next build wipes them out. Tell Claude what you want instead.

## How to publish

Claude never publishes. A person has to press the button.

1. Run `/roblox-release-check <Name>` and fix anything it flags.
2. In Studio, choose **File**, then **Publish to Roblox**.
3. On the Roblox Creator Dashboard, finish the items the checklist says need a person:
   - a game icon and thumbnails
   - a description and a genre
   - the age rating questions (Roblox calls this the Experience Questionnaire)
4. If your game sells game passes for Robux, create them on the Creator Dashboard after you publish. Then give Claude the pass ID numbers to put in the game.
5. Run `/release-game <Name>` so the version you published is saved with a number.

Parents: publishing puts the game on a Roblox account, under that account's name. Decide together whose account it is and who presses the button.

## Common problems

These come from `docs/LESSONS.md`, the list of things we learned the hard way.

| Problem | Fix |
|---|---|
| Claude says it cannot see Roblox Studio | Check that **Enable Studio as MCP server** is on in Studio. Then start a new Claude Code session. The bridge only loads when a session starts. |
| Claude tests the wrong game | Close every Studio window but the one for your game. |
| Changes do not show up in Studio | Without Rojo, reopen the new game file after each build. With Rojo, you need two clicks in Studio: **Plugins**, **Rojo**, **Connect**, and then **Accept**. Forgetting Accept looks just like a broken link. |
| Rojo will not start | Only one Rojo can run at a time. Ask Claude to stop the old one. |
| A change you made in Studio is gone | Changes made by hand in Studio are not saved to the game files. Ask Claude to make the change. |
| Studio freezes during a test | Claude ran one long check. Ask it to use short checks instead. |
| A red line about `rbxassetid://203785492` | That message comes from Studio, not your game. Ignore it. |
| Saving does not work when you test in Studio | In Studio, open **Game Settings**, then **Security**, and turn on **Enable Studio Access to API Services**. Careful: tests then write to the real game's saved data. |
| The code checker says it is missing `roblox` | Ask Claude to run `selene generate-roblox-std` once. |
| Installing a tool with Rokit gets stuck | Ask Claude to run `rokit trust` for that tool first, then add it. |
| Claude clicks around your screen and it goes badly | Ask it to use the Studio bridge instead of screen control. The bridge is faster and makes fewer mistakes. |

## Honest limits

- **This is not one click.** The first setup takes a little patience. A grown-up should do it with younger kids.
- **Built and tested on a Mac.** The steps should carry over to Windows, but we have not tested them there. The backup tool `tools/studio_mcp.py` looks for Studio in the Mac location. On Windows, use Quick connect in Studio.
- **One Pro session has usage limits.** A long building session can use up your limit. Then you wait for it to reset. Using the Sonnet model for everyday work makes your limit last longer. Save bigger models for hard problems.
- **An hour gets you a first playable game.** It does not get you a polished one. Expect to keep testing and fixing.
- **Publishing is not the same as fully public.** Before a game is ready for everyone, Roblox asks for more: an icon and thumbnails, a description and genre, and the age rating questions. Game passes need IDs made on the Creator Dashboard. These are Roblox's rules, not ours, and Roblox can change them. Check the [Roblox Creator docs](https://create.roblox.com/docs) for the current list.
- **No copied characters or brands.** Roblox removes games that use other companies' characters, names or logos. The kit tells Claude to make original ones.
- **Claude makes mistakes.** It can write a bug, or say a test passed when the game still feels wrong. Play the game yourself.
- **It only tests one player.** Testing two or more players together is still a job for people.
- **Back up your work.** If you know git, keep your copy in a private GitHub repository. If you do not, copy the folder somewhere safe now and then.

## The worked example: Mini Army TD

`games/MiniArmyTD` holds the finished game: little green army men defend four towers from waves of red enemies. To open it, ask Claude to "build MiniArmyTD and tell me which file to open", or run:

```bash
python3 tools/build_place.py games/MiniArmyTD
```

Then open the `.rbxlx` file it names in Studio and press Play.

Use it to see how a finished game is laid out, and ask Claude to explain any part of it. Please build your own game instead of uploading a copy of this one.

## Licence

MIT. See [LICENSE](LICENSE). Use it, change it and share it.

This kit is not made by, or connected to, Roblox or Anthropic.
