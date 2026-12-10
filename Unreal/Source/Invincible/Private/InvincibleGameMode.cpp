#include "InvincibleGameMode.h"

#include "GameFramework/PlayerController.h"
#include "InvincibleHeroCharacter.h"

AInvincibleGameMode::AInvincibleGameMode()
{
    DefaultPawnClass = AInvincibleHeroCharacter::StaticClass();
    PlayerControllerClass = APlayerController::StaticClass();
    bStartPlayersAsSpectators = false;
}
