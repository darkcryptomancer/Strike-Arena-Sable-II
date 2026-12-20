@echo off
title STRIKE ARENA - Sable II
echo Lancement du serveur local sur http://localhost:8080 ...
start "" "http://localhost:8080"
python serve.py 8080
pause
