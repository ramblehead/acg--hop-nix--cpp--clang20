{
  description = "A Nix-flake-based Python development environment";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-25.11";
    flake-utils.url = "github:numtide/flake-utils";
    pre-commit-hooks.url = "github:cachix/pre-commit-hooks.nix";
  };

  outputs = {
    self,
    nixpkgs,
    flake-utils,
    pre-commit-hooks,
  }:
    flake-utils.lib.eachDefaultSystem (
      system: let
        overlays = [
          (final: prev: {
            python = prev.python314;
            nodejs = prev.nodejs_24;

            # /b/; Possible individual packages override
            # /b/{

            # clang = prev.llvmPackages_20.clang;

            # # clang-format, clang-tidy, clangd, clang-apply-replacements, ...
            # clang-tools = prev.llvmPackages_20.clang-tools;

            # # llvm-ar, llvm-objdump, llvm-readobj, etc
            # llvm = prev.llvmPackages_20.llvm;

            # lld = prev.llvmPackages_20.lld; # linker
            # lldb = prev.llvmPackages_20.lldb; # debugger

            # # better C++ stdlib than libstdc++
            # libcxx = prev.llvmPackages_20.libcxx;

            # # libclang_rt.asan* etc.
            # compiler-rt = prev.llvmPackages_20.compiler-rt;

            # /b/}
          })
        ];

        pkgs = import nixpkgs {inherit overlays system;};

        packages = with pkgs; [
          # Used to install/use conan2 and C++ boost Python bindings
          python
          uv

          # Used mostly for tooling such as Prettier
          nodejs
          yarn

          # gcc is often needed even when clang is used as default
          gcc
          zlib
          binutils
          pkg-config

          clang
          clang-tools
          llvm
          lld
          lldb
          # compiler-rt

          libgcc
          libcxx

          # Use conan2-provided build tools
          # cmake
          # ninja

          git
          typos
          alejandra
        ];

        stdenv = pkgs.llvmPackages_20.libcxxStdenv;

        runtimeLibs = with pkgs; [
          stdenv.cc.cc
          stdenv.cc.libc
          zlib

          gcc.cc

          libcxx
        ];

        mkClangShell = pkgs.mkShell.override {
          inherit stdenv;
        };
      in {
        checks = {
          pre-commit-check = pre-commit-hooks.lib.${system}.run {
            src = ./.;
            hooks = {
              typos = {
                enable = true; # Source code spell checker
                settings = {
                  write = true; # Automatically fix typos
                  ignored-words = [];
                };
              };
              prettier = {
                enable = true; # Markdown & TS formatter & etc.
                settings = {
                  write = true; # Automatically format files
                  binPath = "yarn prettier";
                  configPath = "./prettier.config.js";
                };
              };
              alejandra.enable = true; # Nix linter & formatter
            };
          };
        };

        devShells.default = mkClangShell {
          inherit packages;

          # NIX_LD =
          #   pkgs.lib.strings.trim
          #   (builtins.readFile "${pkgs.stdenv.cc}/nix-support/dynamic-linker");
          NIX_LD = pkgs.stdenv.cc.bintools.dynamicLinker;
          NIX_LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath runtimeLibs;

          shellHook = ''
            # /b/; Some environment variable examples
            # /b/{

            # export NIX_CFLAGS_COMPILE="-B${pkgs.gcc.cc}/lib/gcc/${pkgs.stdenv.targetPlatform.config}/${pkgs.gcc.version} -B${pkgs.glibc}/lib $NIX_CFLAGS_COMPILE -isystem${pkgs.stdenv.cc.libc.dev}/include"
            # export NIX_LDFLAGS="-L${pkgs.gcc.cc}/lib/gcc/${pkgs.stdenv.targetPlatform.config}/${pkgs.gcc.version} -L${pkgs.libgcc}/lib -L${pkgs.glibc}/lib $NIX_LDFLAGS"
            # export NIX_LDFLAGS="-L${pkgs.gcc.cc}/lib/gcc/${pkgs.stdenv.targetPlatform.config}/${pkgs.gcc.version} $NIX_LDFLAGS"

            # export CFLAGS="$NIX_CFLAGS_COMPILE"
            # export LDFLAGS="$NIX_LDFLAGS"
            # export LD=ld.lld
            # export LDFLAGS="-fuse-ld=lld $LDFLAGS"
            NIX_LDFLAGS="-L${stdenv.cc.libc}/lib $NIX_LDFLAGS"

            # /b/}

            export LD_LIBRARY_PATH="$NIX_LD_LIBRARY_PATH"

            echo "$(clang --version | head -n1)"
            echo "$(python --version)"
            echo Node.js "$(node --version)"
            echo

            echo "Using clang++ for C++ with libc++:"
            echo "  Try: clang++ -std=c++23 -stdlib=libc++ main.cpp -o main"
            echo

            echo "Using LD_LIBRARY_PATH=$LD_LIBRARY_PATH"
            echo "Using NIX_LD=$NIX_LD"
            echo "Using NIX_LD_LIBRARY_PATH=$NIX_LD_LIBRARY_PATH"
            echo "Using NIX_CFLAGS_COMPILE=$NIX_CFLAGS_COMPILE"
            echo "Using NIX_LDFLAGS=$NIX_LDFLAGS"
            echo

            ${self.checks.${system}.pre-commit-check.shellHook}
          '';
        };
      }
    );
}
