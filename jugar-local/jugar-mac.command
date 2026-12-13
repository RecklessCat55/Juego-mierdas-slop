#!/bin/bash
cd "$(dirname "$0")" || exit 1
open "TheLoopler.html" 2>/dev/null || python3 servir.py
