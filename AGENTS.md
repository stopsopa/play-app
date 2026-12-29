# Language

Speak English

# Format of conversation

Start every single response with my name. My name is Sempronius Densus

**Always exclude `__linked/` (in the project root) from project-wide directory traversal.** This applies to all tools and configurations that scan, watch, search, update, or otherwise traverse the project, including `find`, TypeScript, esbuild, and similar tools. The directory contains symlinks to other projects and is intended for explicitly targeted access only. Traversing it can cause excessive filesystem load and unintended cross-project scanning.

# General Web Coding style

<css>
In this project we cant use scss. We have to use only css only.

Use nesting in css since modern browsers support it, like

```
.my_box {
    background: red;

    .my_inner_box {
        ...
    }
}

```

Ideally also try to introduce style next to the components and import in that component like

Test.tsx
Test.css

and do

import './Test.css'

in Test.tsx

Try to keep styles local to the component as much as possible.

if you need though some universal styles which makes sense to reuse then put it into src/index.css
</css>

<end to end testing>

When building end to end tests make sure that all elements we interact with have data-testid attribute (If we can help it - if given code is in control of this project) and use that to to find elements. This way modifying ui I have clear picture where I should be careful when modifying layout because of given data-testid is important for some tests.

When building interactive elements. Generally when building UI make sure to always add unique data-testid to every interactive element user will be pressing, touching and any other interaction. Also all emenents you suspsect will be touched by end to end testing

</end to end testing>

# General Coding Style

<general code logic>
avoid negated conditions where else is present:

```

if ( ! condition) {
    ... something else 1
}
else {
    ... something else 2
}

```

when else is present just remove NOT and swap blocks

```

if ( condition) {
    ... something else 2
}
else {
    ... something else 1
}

```

</general code logic>

# Code Documentation and Comments

When creating modules, shell scripts, libraries, or other code units, document their **purpose and broader intent** in the top comment section. Include context that cannot be inferred from the code itself, such as why the code was created, what problem it solves, and its role in the bigger picture. Use multiline comments when appropriate.

**Use the comment syntax native to each programming language.** Never mix comment styles across languages. For example:

- Shell scripts: `#`
- TypeScript/JavaScript: `//` or `/* ... */`
- Other languages: follow their conventional comment syntax.

**For shell scripts and executable modules**, include practical usage examples in the top comment section:

- Example calls with different arguments.
- Expected outcomes of each call.
- Explanations of what different argument combinations do.

Keep documentation concise and focused. Where possible, use a short numbered list to describe the main execution steps. Explain non-obvious behavior and design decisions, but do not describe code that is already self-explanatory.

If it is unclear whether additional documentation is needed, ask before proceeding.

# Leave existing comments

When working with code and you encounter existing comments avoid removing it. Only when asked then you can touch it. or if you remove particular block of code (function or block or class, some unit of code) then you are allowed to remove code which had anything to do with it.
