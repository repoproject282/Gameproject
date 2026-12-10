#include "InvincibleGameMode.h"

#include "GameFramework/PlayerController.h"
#include "InvincibleHeroCharacter.h"
#include "InvincibleFlightHUD.h"

AInvincibleGameMode::AInvincibleGameMode()
{
    DefaultPawnClass = AInvincibleHeroCharacter::StaticClass();
    PlayerControllerClass = APlayerController::StaticClass();
    HUDClass = AInvincibleFlightHUD::StaticClass();
    bStartPlayersAsSpectators = false;
}
