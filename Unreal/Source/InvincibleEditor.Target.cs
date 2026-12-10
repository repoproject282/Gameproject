using UnrealBuildTool;

public class InvincibleEditorTarget : TargetRules
{
    public InvincibleEditorTarget(TargetInfo Target) : base(Target)
    {
        Type = TargetType.Editor;
        DefaultBuildSettings = BuildSettingsVersion.V5;
        ExtraModuleNames.Add("Invincible");
    }
}
