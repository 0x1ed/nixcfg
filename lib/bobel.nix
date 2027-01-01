# Flat multi-host structure inspired by Lamina: https://github.com/iynaix/lamina
# Files return one descriptor or a list: tag/hosts/common/nixos/darwin/packages.
{ lib, nixpkgs, ... }:

let
  platform =
    system:
    if !builtins.isString system then
      null
    else if lib.hasSuffix "-linux" system then
      "nixos"
    else if lib.hasSuffix "-darwin" system then
      "darwin"
    else
      null;

  asList = value: if builtins.isList value then value else [ value ];
  moduleFields = [
    "common"
    "nixos"
    "darwin"
  ];
  descriptorFields = [
    "tag"
    "hosts"
    "common"
    "nixos"
    "darwin"
    "packages"
  ];
  hasModules = descriptor: lib.any (field: builtins.hasAttr field descriptor) moduleFields;

  recursivelyImport =
    dir:
    let
      files = lib.fileset.toList (lib.fileset.fileFilter (file: file.hasExt "nix") dir);
      visible =
        file:
        let
          relative = lib.removePrefix (toString dir + "/") (toString file);
        in
        !(lib.any (part: lib.hasPrefix "_" part) (lib.splitString "/" relative));
    in
    builtins.sort (a: b: toString a < toString b) (builtins.filter visible files);

  importFile =
    file:
    let
      value = import file;
      descriptors = asList value;
    in
    if descriptors == [ ] then
      throw "Bobel: ${toString file} returned an empty descriptor list."
    else
      map (
        descriptor:
        if !builtins.isAttrs descriptor then
          throw "Bobel: ${toString file} must return descriptor attrsets."
        else
          {
            inherit descriptor;
            file = toString file;
          }
      ) descriptors;

  isDirectory = path: (builtins.tryEval (builtins.readDir path)).success;
  load =
    paths:
    lib.concatMap (
      entry:
      let
        path = if builtins.isPath entry then entry else builtins.toPath entry;
      in
      if !builtins.pathExists path then
        throw "Bobel: path does not exist: ${toString path}"
      else if isDirectory path then
        lib.concatMap importFile (recursivelyImport path)
      else
        importFile path
    ) (asList paths);

  matches =
    descriptor: name: host:
    let
      tags = if builtins.isAttrs host && builtins.isList (host.tags or null) then host.tags else [ ];
      tagMatches =
        !(descriptor ? tag) || (builtins.isString descriptor.tag && lib.elem descriptor.tag tags);
      hostMatches =
        !(descriptor ? hosts) || (builtins.isList descriptor.hosts && lib.elem name descriptor.hosts);
    in
    tagMatches && hostMatches;

  selected =
    descriptor: name: host: system:
    let
      p = platform system;
    in
    matches descriptor name host
    && (descriptor ? common || (p != null && builtins.hasAttr p descriptor));

  asModule =
    entry: system:
    let
      inherit (entry) descriptor;
      p = platform system;
      common = if descriptor ? common then asList descriptor.common else [ ];
      specific = if builtins.hasAttr p descriptor then asList descriptor.${p} else [ ];
    in
    {
      _file = entry.file;
      imports = common ++ specific;
    };

  defaultNixosSystem = import "${nixpkgs}/nixos/lib/eval-config.nix";

  buildHost =
    name: host: descriptors: args:
    let
      system = host.system or "x86_64-linux";
      p = platform system;
      tags = host.tags or [ ];
      chosen = builtins.filter (entry: selected entry.descriptor name host system) descriptors;
      builder =
        if p == "nixos" then
          args.nixosSystem or defaultNixosSystem
        else if p == "darwin" then
          if args.darwinSystem != null then
            args.darwinSystem
          else
            throw "Bobel: darwinSystem is required for Darwin hosts."
        else
          throw "Bobel: unsupported system '${toString system}'.";
      platformModules = if p == "nixos" then args.nixosModules or [ ] else args.darwinModules or [ ];
      specialArgs =
        (args.specialArgs or { })
        // (host.specialArgs or { })
        // {
          inherit system tags;
          host = name;
          platform = p;
        };
    in
    builder {
      inherit system specialArgs;
      modules =
        (args.commonModules or [ ])
        ++ platformModules
        ++ (host.modules or [ ])
        ++ map (entry: asModule entry system) chosen
        ++ [ { networking.hostName = name; } ];
    };

  validate =
    hosts: descriptors:
    let
      names = lib.attrNames hosts;
      tagsOf =
        name:
        let
          host = hosts.${name};
        in
        if builtins.isAttrs host && builtins.isList (host.tags or null) then host.tags else [ ];
      hostTags = lib.unique (lib.concatMap tagsOf names);
      descriptorTags = lib.unique (
        lib.concatMap (
          entry:
          let
            tag = entry.descriptor.tag or null;
          in
          lib.optionals (builtins.isString tag) [ tag ]
        ) descriptors
      );
      hostErrors = lib.concatMap (
        name:
        let
          host = hosts.${name};
        in
        if !builtins.isAttrs host then
          [ "Host '${name}' must be an attrset." ]
        else
          (lib.optionals (platform (host.system or null) == null) [
            "Host '${name}' needs a supported Linux or Darwin system."
          ])
          ++ (lib.optionals (
            !(builtins.isList (host.tags or null))
            || !(lib.all (tag: builtins.isString tag && tag != "") (tagsOf name))
          ) [ "Host '${name}' must define tags as a list of non-empty strings (use [] when none apply)." ])
      ) names;
      tagErrors = lib.concatMap (
        name:
        lib.concatMap (
          tag:
          lib.optionals (
            !lib.any (
              entry: (entry.descriptor.tag or null) == tag && matches entry.descriptor name hosts.${name}
            ) descriptors
          ) [ "Host '${name}' uses tag '${tag}', but no descriptor matches it." ]
        ) (tagsOf name)
      ) names;
      descriptorErrors = lib.concatMap (
        entry:
        let
          d = entry.descriptor;
          inherit (entry) file;
          hasSelector = d ? tag || d ? hosts;
          validTag = !(d ? tag) || (builtins.isString d.tag && d.tag != "");
          validHosts =
            !(d ? hosts)
            || (
              builtins.isList d.hosts && d.hosts != [ ] && lib.all (h: builtins.isString h && h != "") d.hosts
            );
          unknownFields = builtins.filter (field: !(lib.elem field descriptorFields)) (lib.attrNames d);
        in
        (lib.optionals (unknownFields != [ ]) [
          "${file}: unknown fields: ${lib.concatStringsSep ", " unknownFields}."
        ])
        ++ (lib.optionals (!hasModules d && !(d ? packages)) [
          "${file}: descriptor must define a module or packages."
        ])
        ++ (lib.optionals (hasModules d && !hasSelector) [
          "${file}: module descriptor needs 'tag' or 'hosts'."
        ])
        ++ (lib.optionals (!validTag) [ "${file}: 'tag' must be one non-empty string." ])
        ++ (lib.optionals (!validHosts) [ "${file}: 'hosts' must be a non-empty list of host names." ])
      ) descriptors;
      unusedTags = builtins.filter (tag: !(lib.elem tag hostTags)) descriptorTags;
    in
    hostErrors
    ++ tagErrors
    ++ descriptorErrors
    ++ map (tag: "No host uses descriptor tag '${tag}'.") unusedTags;

in
{
  inherit recursivelyImport;

  mkHost =
    name: args:
    let
      descriptors = load (args.modules or [ ]);
      host = args // {
        system = args.system or "x86_64-linux";
        tags = args.tags or [ ];
      };
    in
    buildHost name host descriptors args;

  mkHosts =
    {
      hosts,
      modules,
      specialArgs ? { },
      commonModules ? [ ],
      nixosModules ? [ ],
      darwinModules ? [ ],
      nixosSystem ? defaultNixosSystem,
      darwinSystem ? null,
      validateTags ? true,
    }:
    let
      descriptors = load modules;
      errors = if validateTags then validate hosts descriptors else [ ];
      args = {
        inherit
          specialArgs
          commonModules
          nixosModules
          darwinModules
          nixosSystem
          darwinSystem
          ;
      };
      build = name: host: buildHost name host descriptors args;
      isPlatform = wanted: host: builtins.isAttrs host && platform (host.system or null) == wanted;
    in
    assert lib.assertMsg (errors == [ ]) (
      "Bobel validation failed:\n" + lib.concatStringsSep "\n" (map (error: "  - ${error}") errors)
    );
    {
      nixosConfigurations = lib.mapAttrs build (lib.filterAttrs (_: host: isPlatform "nixos" host) hosts);
      darwinConfigurations = lib.mapAttrs build (
        lib.filterAttrs (_: host: isPlatform "darwin" host) hosts
      );
    };

  mkPackages =
    pkgs: modules: packageArgs:
    lib.foldl' (
      result: entry:
      let
        value = entry.descriptor.packages or { };
        packages =
          if builtins.isFunction value then
            value (
              {
                inherit pkgs;
                inherit (pkgs.stdenv.hostPlatform) system;
              }
              // packageArgs
            )
          else
            value;
      in
      result // packages
    ) { } (load modules);
}
