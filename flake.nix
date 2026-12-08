{
  description = "A flake for developing and building my personal blog";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    tola.url = "github:tola-rs/tola-ssg";
  };

  outputs = { self, nixpkgs, flake-utils, tola }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        tolaPkg = tola.packages.${system}.default;
        prepImg = pkgs.writeShellApplication {
          name = "prep-img";
          runtimeInputs = [
            pkgs.imagemagick
            pkgs.exiftool
            pkgs.coreutils
          ];
          text = ''
            usage() {
              cat <<'EOF'
            Usage: prep-img [-w MAX_PX] [-q QUALITY] [-o OUT_DIR] [--png] <image>...

            Resize, auto-orient, convert to sRGB, strip all EXIF/GPS/XMP/IPTC metadata,
            and encode images as WebP (or lossless PNG with --png).

            Options:
              -w MAX_PX   Max width/height in pixels (default: 1600, never upscales)
              -q QUALITY  WebP quality 1-100 (default: 82)
              -o OUT_DIR  Output directory (default: static/web-assets/images)
              --png       Output lossless PNG instead of WebP (best for screenshots)
              -h, --help  Show this help
            EOF
            }

            max_px=1600
            quality=82
            out_dir="static/web-assets/images"
            ext="webp"

            while [ "$#" -gt 0 ]; do
              case "$1" in
                -w)
                  max_px="$2"
                  shift 2
                  ;;
                -q)
                  quality="$2"
                  shift 2
                  ;;
                -o)
                  out_dir="$2"
                  shift 2
                  ;;
                --png)
                  ext="png"
                  shift
                  ;;
                -h|--help)
                  usage
                  exit 0
                  ;;
                --)
                  shift
                  break
                  ;;
                -*)
                  echo "Unknown option: $1" >&2
                  usage >&2
                  exit 1
                  ;;
                *)
                  break
                  ;;
              esac
            done

            if [ "$#" -eq 0 ]; then
              usage >&2
              exit 1
            fi

            mkdir -p "$out_dir"

            for src in "$@"; do
              if [ ! -f "$src" ]; then
                echo "Error: file not found: $src" >&2
                exit 1
              fi

              base="$(basename "$src")"
              stem="''${base%.*}"
              dest="$out_dir/$stem.$ext"

              if [ "$ext" = "png" ]; then
                magick "$src" \
                  -auto-orient \
                  -colorspace sRGB \
                  -strip \
                  -resize "''${max_px}x''${max_px}>" \
                  "$dest"
              else
                magick "$src" \
                  -auto-orient \
                  -colorspace sRGB \
                  -strip \
                  -resize "''${max_px}x''${max_px}>" \
                  -quality "$quality" \
                  "$dest"
              fi

              src_size="$(numfmt --to=iec --suffix=B "$(stat -c%s "$src")")"
              dest_size="$(numfmt --to=iec --suffix=B "$(stat -c%s "$dest")")"
              echo "$src ($src_size) -> $dest ($dest_size)"
            done
          '';
        };
      in
      {
        packages.tola = tolaPkg;
        packages.website = pkgs.stdenvNoCC.mkDerivation {
          pname = "plamper-blog";
          version = "0.1.0";
          src = ./.;
          nativeBuildInputs = [ tolaPkg ];
          buildPhase = ''
            rm -rf public
            tola build --pure
          '';
          installPhase = ''
            cp -r public "$out"
          '';
        };
        packages.default = self.packages.${system}.website;
        devShells.default = pkgs.mkShell {
          packages = [
            tolaPkg
            pkgs.imagemagick
            pkgs.exiftool
            prepImg
          ];
          shellHook = ''
            if command -v git >/dev/null 2>&1 && git rev-parse --git-dir >/dev/null 2>&1; then
              current_hooks="$(git config --local --get core.hooksPath || true)"
              if [ "$current_hooks" != ".githooks" ]; then
                git config --local core.hooksPath .githooks
              fi
            fi
          '';
        };
      }
    );
}
