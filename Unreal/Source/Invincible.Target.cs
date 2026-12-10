using UnrealBuildTool;

public class InvincibleTarget : TargetRules
{
    public InvincibleTarget(TargetInfo Target) : base(Target)
    {
        Type = TargetType.Game;
        DefaultBuildSettings = BuildSettingsVersion.V5;
        ExtraModuleNames.Add("Invincible");
    }
}
