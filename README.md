 #🐍 COAL Snake Game – Assembly Language

A graphical Snake Game developed using Assembly Language as a Computer Organization and Assembly Language (COAL) course project.

## 📌 About the Project

This project is an implementation of the classic Snake Game using low-level Assembly Language programming. The game runs in graphical mode and is assembled and executed using MASM 6.15 through DOSBox.

🛠️ Technologies & Tools

- Assembly Language
- MASM 6.15 (Microsoft Macro Assembler)
- DOSBox
- Notepad (Code Editor)

## ⚙️ Development Environment

The source code was written in Notepad and saved with the `.ASM` extension. MASM 6.15 was used to assemble the program, while DOSBox provided the environment to execute it.

## 🚀 How to Run

1. Install DOSBox.
2. Set up MASM 6.15.
3. Place `COALGAME.ASM` in the MASM615 directory.
4. Open DOSBox and mount the directory:

```asm
mount c c:\masm615
c:
```

5. Assemble the source code:

```asm
masm coalgame.asm;
```

6. Link the object file:

```asm
link coalgame.obj;
```

7. Execute the game:

```asm
coalgame.exe
```

## 📸 Screenshots

Screenshots of the game are available in the `screenshots` folder.

## 🎓 Academic Project

**Course:** Computer Organization and Assembly Language (COAL)

**Project:** Snake Game

**Language:** Assembly Language

**Author:** Nayab Siddiqua
