TERMUX_PKG_HOMEPAGE=https://github.com/HarryL0L/Veena-music
TERMUX_PKG_DESCRIPTION="Modular music player with a living, Material You style interface"
TERMUX_PKG_LICENSE="GPL-3.0"
TERMUX_PKG_LICENSE_FILE="LICENSE, LICENSE-BRICKS.md"
TERMUX_PKG_MAINTAINER="@HarryL0L"
TERMUX_PKG_VERSION=0.2.0
TERMUX_PKG_SRCURL=git+https://github.com/HarryL0L/Veena-music
TERMUX_PKG_GIT_BRANCH=main
# Sound goes through ALSA into PulseAudio (alsa-plugins makes PulseAudio
# ALSA's default), so the desktop's volume controls see Veena.
TERMUX_PKG_DEPENDS="alsa-lib, alsa-plugins, fontconfig, hicolor-icon-theme, libwayland, libx11, libxcursor, libxi, libxkbcommon, libxrandr, pulseaudio"
# Japanese, Chinese and Korean song titles and lyrics.
TERMUX_PKG_RECOMMENDS="otf-noto-sans-cjk"
TERMUX_PKG_BUILD_DEPENDS="libxcb"
TERMUX_PKG_BUILD_IN_SRC=true

# Crates whose "linux" code paths should apply to Termux, the way alacritty
# and wezterm are built:
# - windowing: X11 and Wayland, as on Linux;
# - fontique: fontconfig, which finds Termux's fonts and falls back per
#   script (CJK and so on); its Android path only reads /system/fonts;
# - cpal: ALSA (into PulseAudio) instead of AAudio, so Plasma and other
#   desktops list Veena in their volume controls and show it playing.
_LINUX_PATH_CRATES="winit i-slint-backend-winit i-slint-backend-selector slint
softbuffer glutin glutin_egl_sys glutin_glx_sys smithay-client-toolkit
wayland-cursor x11rb accesskit_winit arboard fontique yeslogic-fontconfig-sys
cpal"

# Runs before the *.patch files are applied: they patch vendored crates
# (after the linux/android swap), so the vendor folder must exist by then.
termux_step_post_get_source() {
	termux_setup_rust

	cargo vendor --versioned-dirs vendor > "$TERMUX_PKG_TMPDIR"/vendor-config.toml

	local name dir
	for name in $_LINUX_PATH_CRATES; do
		for dir in vendor/"$name"-[0-9]*; do
			[ -d "$dir" ] || continue
			find "$dir" -type f \( -name '*.rs' -o -name Cargo.toml \) -print0 | \
				xargs -0 sed -i \
				-e 's|"android"|"disabling_this_because_it_is_for_building_an_apk"|g' \
				-e 's|"linux"|"android"|g' \
				-e 's|libxkbcommon.so.0|libxkbcommon.so|g' \
				-e 's|libxkbcommon-x11.so.0|libxkbcommon-x11.so|g' \
				-e 's|libxcb.so.1|libxcb.so|g' \
				-e 's|libfontconfig.so.1|libfontconfig.so|g' \
				-e "s|\"/tmp|\"$TERMUX_PREFIX/tmp|g"
		done
	done
}

termux_step_pre_configure() {
	termux_setup_rust

	# Edited crates no longer match their file checksums; keep the
	# package checksum the lock file checks.
	local name dir
	for name in $_LINUX_PATH_CRATES; do
		for dir in vendor/"$name"-[0-9]*; do
			[ -f "$dir/.cargo-checksum.json" ] || continue
			sed -i 's/"files":{[^}]*}/"files":{}/' "$dir/.cargo-checksum.json"
		done
	done

	mkdir -p .cargo
	cp "$TERMUX_PKG_TMPDIR"/vendor-config.toml .cargo/config.toml
}

termux_step_make() {
	cargo build \
		--jobs "$TERMUX_PKG_MAKE_PROCESSES" \
		--target "$CARGO_TARGET_NAME" \
		--release \
		--offline \
		-p veena-desktop
}

termux_step_make_install() {
	install -Dm755 -t "$TERMUX_PREFIX/bin" \
		"target/$CARGO_TARGET_NAME/release/veena-desktop"
	install -Dm644 apps/desktop/veena-desktop.desktop \
		"$TERMUX_PREFIX/share/applications/veena-desktop.desktop"
	install -Dm644 apps/desktop/data/veena-music.svg \
		"$TERMUX_PREFIX/share/icons/hicolor/scalable/apps/veena-music.svg"
}
