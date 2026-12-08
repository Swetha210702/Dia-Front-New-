#!/bin/zsh
cd -- "${0:A:h}"
if ! command -v node >/dev/null 2>&1; then
  echo 'Please install Node.js, then double-click this launcher again.'
  read '?Press Enter to close.'
  exit 1
fi
node start-demo.mjs
