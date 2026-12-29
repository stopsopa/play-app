// github edit  : https://github.com/stopsopa/xx/edit/main/templates/xx.ts

// in order to run any xx command with custom export env var:
// (shopt -s expand_aliases; export ENVFILE=.env.ci; xx "docker up")

// 🚀 -
// ✅ -
// ⚙️  -
// 🗑️  -
// 🛑 -
// to call other xx commands from inside any xx command use:
//    shopt -s expand_aliases && source ~/.bashrc
// after that just do:
//   xx <command_name>
const S = "\\";
const GRAY = "\x1b[38;5;244m",
  BLACK = "\x1b[30m",
  RED = "\x1b[31m",
  GREEN = "\x1b[32m",
  YELLOW = "\x1b[33m",
  BLUE = "\x1b[34m",
  MAGENTA = "\x1b[35m",
  CYAN = "\x1b[36m",
  WHITE = "\x1b[37m",
  BOLD = "\x1b[1m",
  REVERSE = "\x1b[7m",
  RESET = "\x1b[0m";

const enter = `printf '\n${GREEN}Press Enter to continue (any other key exits)...${RESET}\n';old=$(stty -g);stty -icanon -echo
IFS= read -r -n1 k 2>/dev/null||IFS= read -r k;stty "$old"
[ -n "$k" ]&&exit 0;`;

const esc = `printf '\n${GREEN}Press any key to continue (Esc to exit)...${RESET}\n';old=$(stty -g);stty -icanon -echo
IFS= read -r -n1 k 2>/dev/null||IFS= read -r k;stty "$old"
[ "$k" = "$(printf '\\033')" ]&&exit 0;`;

type Command = {
  // required. Shell script, written to xx_generated.sh and executed with /bin/bash
  command: string;
  // default: name of the command. Shown under the menu for the selected row
  description?: string;
  // default: false = run straight away
  // true = ask "Run command?" first (XX_CONFIRM=false skips the question)
  confirm?: boolean;
  // default: false = executed with /bin/bash as a separate process
  // true = sourced in the current shell (cd, export, source venv/bin/activate stay after it ends)
  source?: boolean;
  // default: 0. Lower goes first: negative = top, positive = bottom
  // commands with the same order stay in the order of this file
  order?: number;
};

type Commands = Record<string, Command>;

type Ctx = {
  // arguments given after the name of the command: xx <name> [args]
  args: string[];
  // directory xx was called in. The script of the command is executed there,
  // also when this file lives somewhere else (xx --config <path>, XX_CONFIG)
  cwd: string;
  // absolute path of this file
  configPath: string;
  // absolute path of the directory of this file, to reach files living next to it:
  //   command: `/bin/bash "${ctx.configDir}/xx/tool.sh" "\${@}"`
  configDir: string;
};

export default (setup: Commands, ctx: Ctx): Commands => {
  return {
    help: {
      command: `
set -e

cat <<EEE

  🐙 GitHub: $(git ls-remote --get-url origin | awk '{\$1=\$1};1' | tr -d '\\n' | sed -E 's/git@github\\.com:([^/]+)\\/(.+)\\.git/https:\\/\\/github.com\\/\\1\\/\\2/g')
EEE

/bin/bash "${ctx.configDir}/check.xcode_version.sh" --help

      `,
      description: "Status of all things",
      source: false,
      confirm: false,
    },
    [`iphone`]: {
      command: `
set -e
/bin/bash "${ctx.configDir}/iphone.sh" "\${@}"
`,
      description: `Build sanemp3 and install it on connected iPhones: menu, or argument: all | <name> | <UDID> | --list  [iphone.sh]`,
    },
    [`provision.check`]: {
      command: `
cat <<EEE

/bin/bash check.provision.sh

EEE

echo -e "\n      Press enter to continue\n"
read

/bin/bash check.provision.sh
`,
      description: `Check provisioning profile expiration`,
      confirm: false,
    },
    [`provision.reset`]: {
      command: `
cat <<EEE

/bin/bash refresh-provisioning-profile.sh

The trick is to turn off the xcode IDE
and then remove provisioning file which is usually somewhere
~ szdz √ ls -la ~/Library/Developer/Xcode/UserData/Provisioning\ Profiles/94759b3d-9252-4052-bdc1-9567072b22b3.mobileprovision
-rw-r--r--  1 szdz  staff  12463  4 Sep 01:03 /Users/szdz/Library/Developer/Xcode/UserData/Provisioning Profiles/94759b3d-9252-4052-bdc1-9567072b22b3.mobileprovision
~ szdz √

WARNING: You just do it once on the mac and then upload to how many phones you need

EEE

echo -e "\n      Press enter to continue\n"
read

/bin/bash refresh-provisioning-profile.sh
`,
      description: `Refresh the Xcode development provisioning profile.`,
      confirm: false,
    },

    ...setup,
  };
};
