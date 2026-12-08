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
            Usage: prep-img [-o OUT_DIR] [-w MAX_PX] [-q QUALITY] [--webp|--png] <image>...

            Copy images into static/web-assets/images and strip all EXIF/GPS/XMP/IPTC
            metadata losslessly (keeping Orientation and ICC_Profile) without re-encoding.
            Tola automatically generates smaller responsive previews at build time while
            the gallery displays the full-resolution original.

            If -w, --webp, or --png is given (or the input is HEIC/HEIF), the image is
            re-encoded via ImageMagick (auto-oriented, sRGB, metadata stripped).

            Options:
              -o OUT_DIR  Output directory (default: static/web-assets/images)
              -w MAX_PX   Optional max width/height in pixels (triggers re-encode, never upscales)
              -q QUALITY  Quality 1-100 when re-encoding (default: 92)
              --webp      Re-encode as WebP
              --png       Re-encode as lossless PNG
              -h, --help  Show this help
            EOF
            }

            max_px=""
            quality=92
            out_dir="static/web-assets/images"
            target_ext=""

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
                --webp)
                  target_ext="webp"
                  shift
                  ;;
                --png)
                  target_ext="png"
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
              src_ext="''${base##*.}"
              src_ext_lower="''${src_ext,,}"

              ext="$target_ext"
              reencode=false
              if [ -n "$max_px" ] || [ -n "$target_ext" ]; then
                reencode=true
              fi

              # Browsers don't render HEIC/HEIF natively; convert to high-quality WebP.
              if [ "$src_ext_lower" = "heic" ] || [ "$src_ext_lower" = "heif" ]; then
                reencode=true
                if [ -z "$ext" ]; then
                  ext="webp"
                fi
              fi

              if [ -z "$ext" ]; then
                ext="$src_ext_lower"
              fi

              dest="$out_dir/$stem.$ext"
              src_size="$(numfmt --to=iec --suffix=B "$(stat -c%s "$src")")"

              if [ "$reencode" = true ]; then
                magick_args=(-auto-orient -colorspace sRGB -strip)
                if [ -n "$max_px" ]; then
                  magick_args+=(-resize "''${max_px}x''${max_px}>")
                fi
                if [ "$ext" != "png" ]; then
                  magick_args+=(-quality "$quality")
                fi
                magick "$src" "''${magick_args[@]}" "$dest"
              else
                if [ "$(realpath "$src")" != "$(realpath -m "$dest")" ]; then
                  cp "$src" "$dest"
                fi
                exiftool -q -q -all= -tagsFromFile @ -Orientation -ICC_Profile -overwrite_original "$dest"
              fi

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
