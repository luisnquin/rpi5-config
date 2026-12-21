let
  luisnquin = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIXW6vsDRgI/AiOdGnQOTyiz1uLFL0o66u0Ahcw9VWyd luis@quinones.pro";
  chimera = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIL9xH4LrR9K3lTDtFN4Rysi33AungKN3w2YgjquBDmz3 root@chimera";
in {
  "wifi.env.age".publicKeys = [luisnquin chimera];
  "cloudflared-chimera.age".publicKeys = [luisnquin chimera];
  "chi-github.age".publicKeys = [luisnquin chimera];
  "chi-builder.age".publicKeys = [luisnquin chimera];
  "chi-android-keystore.age".publicKeys = [luisnquin chimera];
  "chi-android-keystore-pass.age".publicKeys = [luisnquin chimera];
  "upgrade-debug-keystore.age".publicKeys = [luisnquin chimera];
  "upgrade-debug-keystore-pass.age".publicKeys = [luisnquin chimera];
  "repbit-dev-api-url.age".publicKeys = [luisnquin chimera];
  "chi-env.age".publicKeys = [luisnquin chimera];
  "sevastopol-senv.age".publicKeys = [luisnquin chimera];
  "sevastopol-expo-token.age".publicKeys = [luisnquin chimera];
  "sevastopol-qa-keystore.age".publicKeys = [luisnquin chimera];
  "sevastopol-qa-keystore-pass.age".publicKeys = [luisnquin chimera];
  "sevastopol-qa-key-pass.age".publicKeys = [luisnquin chimera];
  "nanovu-stg-secret-key.age".publicKeys = [luisnquin chimera];
  "nanovu-fcm-dev.age".publicKeys = [luisnquin chimera];
  "nanovu-fcm-stg.age".publicKeys = [luisnquin chimera];
  "nanovu-fcm-prod.age".publicKeys = [luisnquin chimera];
}
