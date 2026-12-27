"""Where the scripts find things: `in` holds what fetch.sh brought, `out` what is made of it. ART_IN and ART_OUT move them."""
import os

HERE = os.path.dirname(os.path.abspath(__file__))
IN = os.environ.get("ART_IN", os.path.join(HERE, "in"))
OUT = os.environ.get("ART_OUT", os.path.join(HERE, "out"))
KEEP = os.path.join(OUT, "keep")             # what took long to work out, so that a second run costs nothing
os.makedirs(KEEP, exist_ok=True)
