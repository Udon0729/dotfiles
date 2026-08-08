#!/usr/bin/env bash

# The upstream widget is tied to its author's school account and Firefox
# profile.  Return an inert result without reading any browser profile.
printf '%s\n' '{"header":"Personal schedule not configured","lessons":[],"link":""}'
