;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
(setq doom-theme 'doom-one)

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type t)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "~/org/")


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `after!' block, otherwise Doom's defaults may override your settings. E.g.
;;
;;   (after! PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look up their documentation).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `use-package!' for configuring packages
;; - `after!' for running code after a package has loaded
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.
;; OPTIONAL configuration
;; OPTIONAL configuration
;; Emacs runs in the fedora distrobox with no terminal, and the only pinentry
;; there is pinentry-curses, which needs one. Ask for GPG passphrases in the
;; minibuffer instead (gpg-agent.conf has allow-loopback-pinentry).
(setq epg-pinentry-mode 'loopback)

(setq llm-warn-on-nonfree nil)

;; LLM credentials are kept apart from mail credentials:
;;   ~/.authinfo.gpg      mail only (mu4e, smtpmail, mbsync), "Mail auth" GPG key
;;   ~/.authinfo-llm.gpg  LLM API keys only, "LLM auth" GPG key, one line per
;;                        provider host, e.g.:
;;     machine api.anthropic.com password API-KEY
;; Keys are read lazily from the LLM file alone, and only when a request
;; actually goes to that provider, so the local model never decrypts anything
;; and no LLM backend ever touches the mail file.
(defvar my/llm-authinfo-file "~/.authinfo-llm.gpg")

(defun my/llm-api-key (host)
  "Return the API key for HOST from `my/llm-authinfo-file' only."
  (require 'auth-source)
  (unless (file-exists-p my/llm-authinfo-file)
    (user-error "No %s; create it with a `machine %s password ...' line"
                my/llm-authinfo-file host))
  (let ((auth-sources (list my/llm-authinfo-file)))
    (or (auth-source-pick-first-password :host host)
        (user-error "No %s entry in %s" host my/llm-authinfo-file))))

;;; gptel (from :tools llm) + gptel-agent
(after! gptel
  ;; Any backend without its own :key looks up its host in the LLM file only.
  (setq gptel-api-key
        (lambda () (my/llm-api-key (gptel-backend-host gptel-backend))))

  ;; Claude: not set up yet. Add an api.anthropic.com line to the LLM file and
  ;; pick it from gptel's menu (SPC o l m) -> Model.
  (gptel-make-anthropic "Claude"
    :stream t
    :key (lambda () (my/llm-api-key "api.anthropic.com"))
    :models '(claude-opus-5-5 claude-sonnet-5-5 claude-haiku-5-5))

  ;; Default: local llmman server (the `sh.brew.llmman' user service, no key). Model names must be
  ;; the full reference `llmman list' shows; a bare name is looked up on
  ;; docker.io/ai.
  (setq gptel-backend
        (gptel-make-openai "llmman"
          :host "127.0.0.1:17434"  ; sh.brew.llmman service, llmman's default port
          :protocol "http"
          :endpoint "/v1/chat/completions"
          :stream t
          :models `((,(intern "hf.co/unsloth/Qwen3.5-9B-GGUF:latest")
                     :description "Qwen 3.5 9B (local, llmman)"
                     :capabilities (media tool-use reasoning)
                     :mime-types ("image/jpeg" "image/png" "image/webp"))))
        gptel-model (intern "hf.co/unsloth/Qwen3.5-9B-GGUF:latest")))

;; Agents and Agent Skills. Skills are read from the standard folders,
;; including ~/.agents/skills and ~/.claude/skills (`gptel-agent-skill-dirs').
;; Start a session with M-x gptel-agent, or apply the gptel-agent preset from
;; gptel's menu in any buffer.
(use-package! gptel-agent
  :after gptel
  :config (gptel-agent-update))

(after! emms-player-mpv
  (setq emms-player-mpv-command-name "flatpak"
        emms-player-mpv-parameters
        '("run" "io.mpv.Mpv"
          "--quiet"
          "--really-quiet"
          "--no-audio-display")))

(after! docker
  (setq docker-command "podman"
        docker-compose-command "podman compose"
        docker-container-tramp-method "podman"))

(after! dockerfile-mode
  (setq dockerfile-docker-command "podman"))

;;; Email: mu4e + mbsync (Gmail)
;; mu and isync come from the fedora distrobox. Mail syncs into ~/Mail/gmail
;; using ~/.config/isyncrc. The address and app password are kept in
;; ~/.authinfo.gpg (outside this repo, mail-only; LLM keys live in
;; `my/llm-authinfo-file'), so nothing personal is stored here:
;;   machine imap.gmail.com login ADDRESS password APP-PASSWORD port 993
;;   machine smtp.gmail.com login ADDRESS password APP-PASSWORD port 587
;; Opening mu4e decrypts that file once (GPG passphrase prompt), which also
;; primes gpg-agent so background mbsync runs can read it.
(after! mu4e
  (require 'auth-source)
  (let ((address (plist-get (car (auth-source-search :host "imap.gmail.com" :max 1))
                            :user)))
    (unless address
      (user-error "No imap.gmail.com entry in auth-sources (~/.authinfo.gpg)"))
    (set-email-account! "gmail"
                        `((user-mail-address      . ,address)
                          (smtpmail-smtp-user     . ,address)
                          (smtpmail-smtp-server   . "smtp.gmail.com")
                          (smtpmail-smtp-service  . 587)
                          (smtpmail-stream-type   . starttls)
                          (mu4e-sent-folder       . "/gmail/[Gmail]/Sent Mail")
                          (mu4e-drafts-folder     . "/gmail/[Gmail]/Drafts")
                          (mu4e-trash-folder      . "/gmail/[Gmail]/Trash")
                          (mu4e-refile-folder     . "/gmail/[Gmail]/All Mail"))
                        t))
  (setq mu4e-update-interval 300          ; run mbsync every 5 minutes
        ;; Gmail exposes labels as folders, so messages don't really move.
        mu4e-index-cleanup nil
        mu4e-index-lazy-check t
        mu4e-maildir-shortcuts
        '((:maildir "/gmail/Inbox"             :key ?i)
          (:maildir "/gmail/[Gmail]/Sent Mail" :key ?s)
          (:maildir "/gmail/[Gmail]/Starred"   :key ?S)
          (:maildir "/gmail/[Gmail]/Drafts"    :key ?d)
          (:maildir "/gmail/[Gmail]/All Mail"  :key ?a))))

;; Large files: Emacs handles a few hundred MB fine, so only hand files above
;; 500 MB to VLF. `vlf-application' is 'dont-ask (custom.el), so they open in
;; VLF without a prompt.
(setq large-file-warning-threshold (* 500 1024 1024))
(require 'vlf-setup)  ; the hook that offers VLF; tiny, so load it eagerly

;; pandoc-mode: on in Markdown buffers, with each file's saved settings loaded.
(add-hook 'markdown-mode-hook #'pandoc-mode)
(add-hook 'pandoc-mode-hook #'pandoc-load-default-settings)
