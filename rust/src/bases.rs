//! The base models trained voices belong to, and how configurations and
//! tensors identify them.

use serde_json::Value;

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Base {
    /// The identifier engines and assets use, see docs/assets.md.
    pub id: &'static str,
    /// The name its publisher uses, which people training on it know.
    pub name: &'static str,
    /// The asset family.
    pub family: &'static str,
}

pub const QWEN3_LARGE: Base = Base {
    id: "qwen3-tts-12hz-1.7b-base",
    name: "Qwen3-TTS 1.7B",
    family: "qwen3_tts",
};
pub const QWEN3_SMALL: Base = Base {
    id: "qwen3-tts-12hz-0.6b-base",
    name: "Qwen3-TTS 0.6B",
    family: "qwen3_tts",
};
pub const INDEXTTS: Base = Base {
    id: "index-tts-2.5",
    name: "IndexTTS 2.5",
    family: "index_tts2",
};
pub const IRODORI_V5_SMALL: Base = Base {
    id: "irodori-v5-small",
    name: "Irodori-TTS v5 Small",
    family: "irodori_tts",
};
pub const IRODORI_V41_SMALL: Base = Base {
    id: "irodori-v4.1-small",
    name: "Irodori-TTS v4 / v4.1 Small",
    family: "irodori_tts",
};
pub const IRODORI_V4_LARGE: Base = Base {
    id: "irodori-v4-large",
    name: "Irodori-TTS v4 Large",
    family: "irodori_tts",
};

pub const ALL: [Base; 6] = [
    QWEN3_LARGE,
    QWEN3_SMALL,
    INDEXTTS,
    IRODORI_V5_SMALL,
    IRODORI_V41_SMALL,
    IRODORI_V4_LARGE,
];

pub fn find(id: &str) -> Option<Base> {
    ALL.into_iter().find(|base| base.id == id)
}

/// What a configuration says about the base model.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Reading {
    Base(Base),
    /// A model Studio has no engine for, by a name for the user.
    Unsupported(String),
    /// Not enough is recorded to tell.
    Unknown,
}

/// Reads an Irodori architecture: the `model` part of a training
/// configuration, the configuration inside a model file, or the architecture
/// a voice records. Several generations share width and depth, so the text
/// encoder has to be known as well.
pub fn irodori(model: &Value) -> Reading {
    let (Some(width), Some(depth)) = (model["model_dim"].as_u64(), model["num_layers"].as_u64())
    else {
        return Reading::Unknown;
    };
    let size = format!("{width} × {depth}");
    if !model["prefix_dim"].is_null() {
        return match (width, depth) {
            (1280, 12) => Reading::Base(IRODORI_V5_SMALL),
            _ => Reading::Unsupported(format!("Irodori-TTS v5 ({size})")),
        };
    }
    let tokenizer = model["text_tokenizer_repo"].as_str().unwrap_or_default();
    let pretrained = model["text_encoder_type"] == "pretrained"
        || tokenizer.contains("modernbert")
        || tokenizer.contains("t5gemma");
    match (width, depth) {
        (2048, 24) => Reading::Base(IRODORI_V4_LARGE),
        (1280, 12) if pretrained => Reading::Base(IRODORI_V41_SMALL),
        _ if pretrained => Reading::Unsupported(format!("Irodori-TTS ({size})")),
        _ if !tokenizer.is_empty() => Reading::Unsupported("Irodori-TTS v1–v3".into()),
        _ => Reading::Unknown,
    }
}

/// Reads a Qwen3-TTS `config.json`.
pub fn qwen3(config: &Value) -> Reading {
    match (
        config["tts_model_size"].as_str(),
        config["talker_config"]["hidden_size"].as_u64(),
    ) {
        (Some("1b7"), _) | (None, Some(2048)) => Reading::Base(QWEN3_LARGE),
        (Some("0b6"), _) | (None, Some(1024)) => Reading::Base(QWEN3_SMALL),
        (Some(size), _) => Reading::Unsupported(format!("Qwen3-TTS {size}")),
        _ => Reading::Unknown,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    #[test]
    fn tells_irodori_generations_of_the_same_size_apart() {
        let config = |extra: Value| {
            let mut config = json!({"model_dim": 1280, "num_layers": 12});
            config
                .as_object_mut()
                .unwrap()
                .extend(extra.as_object().unwrap().clone());
            irodori(&config)
        };
        let modernbert = "sbintuitions/modernbert-ja-310m";
        assert_eq!(
            config(json!({"text_tokenizer_repo": modernbert})),
            Reading::Base(IRODORI_V41_SMALL)
        );
        assert_eq!(
            config(json!({"text_tokenizer_repo": modernbert, "prefix_dim": 768})),
            Reading::Base(IRODORI_V5_SMALL)
        );
        assert!(matches!(
            config(json!({"text_tokenizer_repo": "llm-jp/llm-jp-3-150m"})),
            Reading::Unsupported(_)
        ));
        assert_eq!(config(json!({})), Reading::Unknown);
        assert_eq!(
            irodori(&json!({"model_dim": 2048, "num_layers": 24})),
            Reading::Base(IRODORI_V4_LARGE)
        );
    }

    #[test]
    fn reads_the_size_of_a_qwen3_configuration() {
        assert_eq!(
            qwen3(&json!({"tts_model_size": "0b6"})),
            Reading::Base(QWEN3_SMALL)
        );
        assert_eq!(
            qwen3(&json!({"talker_config": {"hidden_size": 2048}})),
            Reading::Base(QWEN3_LARGE)
        );
        assert_eq!(qwen3(&json!({})), Reading::Unknown);
    }
}
