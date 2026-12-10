# Flo : compagne et assistante personnelle, PWA sur le tailnet (https://nixks.<tailnet>.ts.net), service « flo ».
#
# Le dépôt de Flo est privé (fiche du personnage) : rien de son code n'est ici. Comme Locanalyse, son archive
# (`just archive` dans le dépôt flo) est déposée sur le serveur et chargée par son empreinte (settings.flo.narHash).
# Le module services.flo vient de cette archive ; ce fichier ne fait que le régler.
#
# Secrets (secrets/<machine>.yaml, sops) : flo_oauth_token (jeton `claude setup-token`), flo_login (identité
# Tailscale admise, gardée hors du dépôt public) ; le repli des rappels et les alertes passent par ntfy_topic.
# Sauvegarde : /var/lib/flo dans modules/backup.nix (claude-home exclu).
{ lib, pkgs, settings, nixpkgs-unstable, ... }:
let
  s = settings.flo;
  # L'empreinte (base64) va dans une URL : +, / et = s'échappent.
  narHash = lib.replaceStrings [ "+" "/" "=" ] [ "%2B" "%2F" "%3D" ] s.narHash;
  flo = builtins.getFlake "tarball+file://${s.archive}?narHash=${narHash}";
  # Même Claude Code que la session de l'utilisateur (modules/dev.nix) : seul paquet pris de nixos-unstable.
  claudeCodePkg = (import nixpkgs-unstable {
    system = pkgs.stdenv.hostPlatform.system;
    config.allowUnfreePredicate = pkg: lib.getName pkg == "claude-code";
  }).claude-code;
in
{
  imports = lib.optional s.enable flo.nixosModules.default;

  # optionalAttrs, pas mkIf : désactivé, le module n'est pas importé et ses options n'existent pas.
  config = lib.optionalAttrs s.enable {
    assertions = [
      {
        assertion = s.archive != null && s.narHash != null && s.origin != null;
        message = "flo : archive et narHash (sortie de `just archive`), origin (https://<machine>.<tailnet>.ts.net) sont obligatoires.";
      }
      {
        assertion = settings.backup.enable;
        message = "flo : les secrets flo_* et ntfy_topic sont déclarés par sops ; activer backup (secrets/<machine>.yaml).";
      }
    ];

    sops.secrets = {
      flo_oauth_token = { };
      flo_login = { };
      flo_ntfy_topic = { key = "ntfy_topic"; };
    };

    services.flo = {
      enable = true;
      inherit (s) origin;
      allowedLoginFile = "/run/secrets/flo_login";
      inference = {
        adapter = "claude-cli";
        credentialFile = "/run/secrets/flo_oauth_token";
        claudePackage = claudeCodePkg;
        # Date d'émission du jeton `claude setup-token` (un an de validité) : alerte ntfy à J-30. À changer à chaque
        # renouvellement, avec le secret flo_oauth_token.
        tokenIssuedOn = "2026-12-09";
      };
      ntfy.topicFile = "/run/secrets/flo_ntfy_topic";
    };
  };
}
