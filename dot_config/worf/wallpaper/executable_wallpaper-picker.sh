#!/usr/bin/env bash
# Wallpaper filmstrip: one row of thumbnails above the bottom of the screen.
# Starts at the current wallpaper. Use arrows/scroll to browse, type to filter,
# Enter/click to set it, Esc or SUPER+SHIFT+W again to close.
# Sets through wallpaper.sh, which also restores the choice at login.

DIR=~/Pictures/Wallpapers
THUMBS=~/.cache/wallpaper-picker
SETTER=~/.config/worf/wallpaper/wallpaper.sh

if pgrep -x worf >/dev/null; then
  pkill -x worf
  exit 0
fi

python3 -I ~/.config/worf/wallpaper/wallpaper-thumbs.py --out "$THUMBS"

shopt -s nullglob nocaseglob
files=()
for ext in jpg jpeg png gif webp bmp; do files+=("$DIR"/*."$ext"); done
shopt -u nullglob nocaseglob
((${#files[@]})) || exit 1
mapfile -t files < <(printf '%s\n' "${files[@]}" | sort)

# rotate the list so the strip starts at the wallpaper on screen
current=$(awww query 2>/dev/null | sed -n 's/.*currently displaying: image: //p' | head -n1)
start=0
for i in "${!files[@]}"; do [[ ${files[i]} == "$current" ]] && start=$i && break; done
ordered=("${files[@]:start}" "${files[@]:0:start}")

declare -A by_name
lines=()
for f in "${ordered[@]}"; do
  name=$(basename "${f%.*}")
  key=$(printf '%s' "$(realpath "$f")" | md5sum | cut -d' ' -f1)
  by_name[$name]=$f
  lines+=("img:$THUMBS/$key.png:text:$name")
done

# Fit the single row of thumbnails to the focused monitor and its content.
read -r mw mh < <(hyprctl -j monitors | jq -r '.[] | select(.focused) | if (.transform % 2) == 1 then [(.height / .scale | floor), (.width / .scale | floor)] else [(.width / .scale | floor), (.height / .scale | floor)] end | @tsv')
mw=${mw:-1920}
mh=${mh:-1080}
max_width=$((mw - 160))
(( max_width < 120 )) && max_width=$((mw - 16))
(( max_width < 1 )) && max_width=1
max_thumb_height=$((mh - 180))
(( max_thumb_height < 32 )) && max_thumb_height=32
if (( mw >= mh )); then
  thumb=$((max_thumb_height * mw / mh))
else
  thumb=$max_thumb_height
fi
(( thumb > 300 )) && thumb=300
max_image_width=$((max_width - 80))
(( max_image_width < 1 )) && max_image_width=1
if (( mw >= mh )); then
  max_thumb_width=$max_image_width
else
  max_thumb_width=$((max_image_width * mh / mw))
fi
(( thumb > max_thumb_width )) && thumb=$max_thumb_width
(( thumb < 1 )) && thumb=1

# GTK reserves a square for each image. Remove the empty sides of that square
# so the selection frame follows the actual monitor-shaped thumbnail.
if (( mw >= mh )); then
  image_width=$thumb
  image_height=$(((thumb * mh + mw / 2) / mw))
else
  image_width=$(((thumb * mw + mh / 2) / mh))
  image_height=$thumb
fi
(( image_width < 1 )) && image_width=1
(( image_height < 1 )) && image_height=1
empty_x=$((thumb - image_width))
empty_y=$((thumb - image_height))
left=$((empty_x / 2))
right=$((empty_x - left))
top=$((empty_y / 2))
bottom=$((empty_y - top))
style_dir=${XDG_CACHE_HOME:-$HOME/.cache}/worf-wallpaper
mkdir -p "$style_dir"
style=$style_dir/layout.css
printf '@import url("file:///home/neo/.config/worf/wallpaper.css");\n#img { margin: -%dpx -%dpx -%dpx -%dpx; }\n' \
  "$top" "$right" "$bottom" "$left" > "$style"

visible=$(((max_width - 60) / (image_width + 20)))
(( visible < 1 )) && visible=1
(( visible > ${#lines[@]} )) && visible=${#lines[@]}
width=$((visible * (image_width + 20) + 60))
(( width > max_width )) && width=$max_width
height=$((image_height + 74))

choice=$(printf '%s\n' "${lines[@]}" | ~/.local/bin/worf --show dmenu \
  --style "$style" --prompt "wallpaper" --hide-search true --allow-images true --hide-scroll true \
  --location bottom --width "$width" --height "$((height + 72))" --dynamic-lines false \
  --columns "${#lines[@]}" --image-size "$thumb" \
  --orientation horizontal --halign start --content-halign center)

[[ -z $choice ]] && exit 0
name=${choice##*:text:}
name=${name##*:}
path=${by_name[$name]}
[[ -f $path ]] || exit 1
"$SETTER" set "$path"
