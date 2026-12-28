# Languages

The shell can speak your language. `lang/en.json` holds every word of the shell, the lock and the capture tool. To add
a language, copy it to its code and translate the values:

```sh
cp lang/en.json lang/de.json
```

- What a file leaves out is English. A place can go after the language: `pt_BR.json`, then `pt.json`.
- `{name}` is filled in: keep it as it is, anywhere in the sentence.
- A value with `one` and `other` depends on the number `n`.
- Settings have their English in `data/settings.json`. A language gives `settings.KEY.label`, `.help`, `.unit`, `.placeholder`
  and `.choice.VALUE`, for example `"settings.barSize.label": "Höhe der Leiste"`.
- `date.*` are formats of `Qt.formatDate`; the names of days and months come from the system.

The setting `language` picks one ("auto" is the language of the session). A file in `~/.config/lattice/lang/` goes over the
one in `lang/` and is read again when it is saved, so it can also change single words. `node tests/lang.mjs` checks the files in `lang/`.
