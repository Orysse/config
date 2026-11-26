case "$1" in
  up) brightnessctl set 5%+ > /dev/null ;;
  down) brightnessctl set 5%- > /dev/null ;;
esac

cur=$(brightnessctl get)
max=$(brightnessctl max)
quickshell ipc call -- osd show brightness "$((cur * 100 / max))"
