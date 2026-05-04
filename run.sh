clear

case "$1" in
  *.cu)
    nvcc "$1" -o main -O3 && ./main
    ;;
  *.c)
    clang "$1" -march=native -O3 -o main -lm -lpthread && ./main
    ;;
  *)
    echo "Unsupported file type. Please provide a .cu or .c file."
    ;;
esac

[ -f main ] && rm main

echo
read -p "Press Enter to exit... " bekle