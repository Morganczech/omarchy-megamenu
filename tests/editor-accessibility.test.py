import os
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]
SHELL_DIR = Path("/usr/share/omarchy/shell")


class EditorAccessibilityTest(unittest.TestCase):
    def test_all_qml_editors_stay_qt_readonly_and_use_clipboard_paste(self):
        qml_files = sorted(ROOT.glob("*.qml"))
        self.assertTrue(qml_files)
        raw_editors = []
        pattern = re.compile(r"\b(TextField|TextArea|TextInput|TextEdit)\s*\{")
        for path in qml_files:
            text = path.read_text(encoding="utf-8")
            for match in pattern.finditer(text):
                # Capture the top-level properties of this editor block.
                block = text[match.start():match.start() + 900]
                raw_editors.append((path.name, match.group(1), block))
        self.assertGreaterEqual(len(raw_editors), 4)
        for filename, kind, block in raw_editors:
            with self.subTest(file=filename, kind=kind):
                self.assertRegex(block, r"\breadOnly\s*:\s*true\b")
                self.assertIn("ClipboardPaste", block)

    @unittest.skipUnless(
        shutil.which("qs") and (SHELL_DIR / "Commons").is_dir() and (SHELL_DIR / "Ui").is_dir(),
        "quickshell or Omarchy shell modules are unavailable",
    )
    def test_quickshell_editors_expose_readonly_to_qt_while_writable(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            for item in list(ROOT.glob("*.qml")) + list(ROOT.glob("*.js")):
                (tmp_path / item.name).symlink_to(item)
            (tmp_path / "Commons").symlink_to(SHELL_DIR / "Commons")
            (tmp_path / "Ui").symlink_to(SHELL_DIR / "Ui")
            (tmp_path / "shell.qml").write_text(
                f"""import QtQuick
import Quickshell

ShellRoot {{
  QtObject {{
    id: fakeMenu
    property string pluginDir: "{ROOT}"
    property color foreground: "#ffffff"
    property string fontFamily: "monospace"
    property int cornerRadius: 8
    property int noteDraftToken: 1
    function tr(k) {{ return k }}
    function showStatus(s) {{}}
  }}

  PasteTextField {{
    id: ptf
    pasteMenu: fakeMenu
    text: "hello world"
  }}

  NotePane {{
    id: np
    menu: fakeMenu
  }}

  Timer {{
    interval: 50
    running: true
    repeat: false
    onTriggered: {{
      function fail(msg) {{ console.error("FAIL:", msg); Qt.exit(1); throw new Error(msg) }}
      function assertEq(a, b, msg) {{ if (a !== b) fail(msg + " got=" + a + " want=" + b) }}
      function keyEvt(key, text, mods) {{
        return {{
          key: key,
          text: text || "",
          modifiers: mods || 0,
          accepted: false,
          matches: function(std) {{
            if (std === StandardKey.Paste) return (this.modifiers & Qt.ControlModifier) !== 0 && key === Qt.Key_V
            if (std === StandardKey.Cut) return (this.modifiers & Qt.ControlModifier) !== 0 && key === Qt.Key_X
            if (std === StandardKey.Undo) return (this.modifiers & Qt.ControlModifier) !== 0 && key === Qt.Key_Z
            if (std === StandardKey.Redo) return (this.modifiers & Qt.ControlModifier) !== 0 && key === Qt.Key_Y
            return false
          }}
        }}
      }}

      assertEq(ptf.readOnly, true, "PasteTextField readOnly")
      assertEq(ptf.writable, true, "PasteTextField writable")
      ptf.visible = true
      ptf.enabled = true
      var cp = ptf.children.find(function(c) {{ return typeof c.handleEdit === "function" }})
      ptf.cursorPosition = ptf.length
      cp.handleEdit(keyEvt(Qt.Key_Exclam, "!"))
      assertEq(ptf.text, "hello world!", "insert char")
      cp.handleEdit(keyEvt(Qt.Key_Backspace, "\\b"))
      assertEq(ptf.text, "hello world", "backspace")
      cp.handleEdit(keyEvt(Qt.Key_Backspace, "\\b", Qt.ControlModifier))
      assertEq(ptf.text, "hello ", "ctrl+backspace")
      ptf.cursorPosition = 0
      cp.handleEdit(keyEvt(Qt.Key_Delete, "\\x7f", Qt.ControlModifier))
      assertEq(ptf.text, "", "ctrl+delete")
      cp.handleEdit(keyEvt(Qt.Key_C, "č"))
      assertEq(ptf.text, "č", "unicode char")
      ptf.writable = false
      assertEq(cp.handleEdit(keyEvt(Qt.Key_A, "a")), false, "non-writable ignores edit")
      assertEq(ptf.text, "č", "non-writable keeps text")

      np.draftText = "line1"
      assertEq(np.editorText(), "line1", "NotePane draftText")
      function collectEditors(node, out) {{
        if (!node) return
        if (typeof node.readOnly === "boolean" && typeof node.cursorPosition === "number") out.push(node)
        var kids = node.children || []
        for (var i = 0; i < kids.length; i++) collectEditors(kids[i], out)
      }}
      var noteEditors = []
      collectEditors(np, noteEditors)
      assertEq(noteEditors.length >= 2, true, "NotePane has findInput and editor")
      for (var k = 0; k < noteEditors.length; k++) {{
        assertEq(noteEditors[k].readOnly, true, "NotePane editor readOnly #" + k)
      }}
      console.log("EDITOR_A11Y_OK")
      Qt.quit()
    }}
  }}
}}
""",
                encoding="utf-8",
            )
            runtime_dir = tmp_path / "run"
            runtime_dir.mkdir(mode=0o700)
            env = {
                **os.environ,
                "XDG_RUNTIME_DIR": str(runtime_dir),
                "QT_QPA_PLATFORM": "offscreen",
            }
            proc = subprocess.run(
                ["qs", "-n", "-p", str(tmp_path / "shell.qml")],
                env=env,
                text=True,
                capture_output=True,
                timeout=10,
            )
            combined = proc.stdout + proc.stderr
            self.assertEqual(proc.returncode, 0, combined)
            self.assertIn("EDITOR_A11Y_OK", combined)


if __name__ == "__main__":
    unittest.main()
