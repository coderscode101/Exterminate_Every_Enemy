#!/bin/bash

ps -ww -eo args= | grep '[g]odot' 2>&1
