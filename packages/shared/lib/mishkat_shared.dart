/// Shared design system for the Mishkat user app and the Mishkat admin app.
library;

// Generated design tokens (source of truth: design/tokens/*.json)
export 'src/generated/icon_registry.g.dart';
export 'src/generated/motion_tokens.g.dart';
export 'src/generated/theme_tokens.g.dart';

// Theme
export 'src/theme/mishkat_theme.dart';
export 'src/theme/theme_controller.dart';
export 'src/theme/theme_extension.dart';
export 'src/theme/theme_spec.dart';

// Motion
export 'src/motion/haptics.dart';
export 'src/motion/motion_range.dart';
export 'src/motion/motion_settings.dart';
export 'src/motion/page_transitions.dart';

// Icons
export 'src/icons/mishkat_icon.dart';

// Buttons
export 'src/buttons/button_look.dart';
export 'src/buttons/elastic_slider.dart';
export 'src/buttons/hold_to_confirm_button.dart';
export 'src/buttons/liquid_button.dart';
export 'src/buttons/magnetic_save_button.dart';
export 'src/buttons/share_bloom_button.dart';
export 'src/buttons/slide_to_confirm.dart';

// Components
export 'src/components/glass_container.dart';
export 'src/components/liquid_nav_bar.dart';
export 'src/components/mishkat_card.dart';

// Remote control (backend client, models, cache)
export 'src/generated/remote_defaults.g.dart';
export 'src/remote/api.dart';
export 'src/remote/config_cache.dart';
export 'src/remote/remote_config.dart';
