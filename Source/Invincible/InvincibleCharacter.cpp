#include "InvincibleCharacter.h"

#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "EnhancedInputComponent.h"
#include "EnhancedInputSubsystems.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/SpringArmComponent.h"
#include "InputAction.h"
#include "InputMappingContext.h"
#include "InputModifiers.h"
#include "InputCoreTypes.h"
#include "Engine/LocalPlayer.h"

AInvincibleCharacter::AInvincibleCharacter()
{
    PrimaryActorTick.bCanEverTick = true;
    GetCapsuleComponent()->InitCapsuleSize(42.0f, 96.0f);

    bUseControllerRotationPitch = false;
    bUseControllerRotationYaw = false;
    bUseControllerRotationRoll = false;

    UCharacterMovementComponent* Movement = GetCharacterMovement();
    Movement->bOrientRotationToMovement = true;
    Movement->RotationRate = FRotator(0.0f, 720.0f, 0.0f);
    Movement->MaxWalkSpeed = GroundMaxSpeed;
    Movement->MaxAcceleration = 2400.0f;
    Movement->BrakingDecelerationWalking = 2200.0f;
    Movement->GroundFriction = 8.0f;
    Movement->AirControl = 0.65f;

    CameraBoom = CreateDefaultSubobject<USpringArmComponent>(TEXT("CameraBoom"));
    CameraBoom->SetupAttachment(RootComponent);
    CameraBoom->TargetArmLength = 430.0f;
    CameraBoom->SocketOffset = FVector(0.0f, 70.0f, 65.0f);
    CameraBoom->bUsePawnControlRotation = true;
    CameraBoom->bEnableCameraLag = true;
    CameraBoom->CameraLagSpeed = 12.0f;
    CameraBoom->bEnableCameraRotationLag = true;
    CameraBoom->CameraRotationLagSpeed = 14.0f;

    FollowCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FollowCamera"));
    FollowCamera->SetupAttachment(CameraBoom, USpringArmComponent::SocketName);
    FollowCamera->bUsePawnControlRotation = false;
}

void AInvincibleCharacter::BeginPlay()
{
    Super::BeginPlay();
    FollowCamera->SetFieldOfView(GroundFOV);
}

void AInvincibleCharacter::Tick(float DeltaSeconds)
{
    Super::Tick(DeltaSeconds);

    UCharacterMovementComponent* Movement = GetCharacterMovement();
    const float TargetSpeed = bIsFlying ? (bIsBoosting ? BoostMaxSpeed : CruiseMaxSpeed) : GroundMaxSpeed;
    Movement->MaxFlySpeed = TargetSpeed;
    Movement->MaxAcceleration = bIsFlying ? (bIsBoosting ? 9000.0f : 4800.0f) : 2400.0f;
    Movement->BrakingDecelerationFlying = bIsFlying ? (bIsBoosting ? 1800.0f : 3200.0f) : 0.0f;

    const float TargetFOV = bIsFlying ? (bIsBoosting ? BoostFOV : FlightFOV) : GroundFOV;
    FollowCamera->SetFieldOfView(FMath::FInterpTo(FollowCamera->FieldOfView, TargetFOV, DeltaSeconds, 3.5f));
}

void AInvincibleCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
    Super::SetupPlayerInputComponent(PlayerInputComponent);

    UEnhancedInputComponent* EnhancedInput = Cast<UEnhancedInputComponent>(PlayerInputComponent);
    APlayerController* PlayerController = Cast<APlayerController>(GetController());
    if (!EnhancedInput || !PlayerController)
    {
        return;
    }

    RuntimeMappingContext = NewObject<UInputMappingContext>(this, TEXT("HeroRuntimeMappingContext"));
    auto MakeAction = [this](const TCHAR* Name, EInputActionValueType Type)
    {
        UInputAction* Action = NewObject<UInputAction>(this, Name);
        Action->ValueType = Type;
        return Action;
    };
    auto MapKey = [this](UInputAction* Action, const FKey& Key, bool bNegate = false)
    {
        FEnhancedActionKeyMapping& Mapping = RuntimeMappingContext->MapKey(Action, Key);
        if (bNegate)
        {
            Mapping.Modifiers.Add(NewObject<UInputModifierNegate>(RuntimeMappingContext));
        }
    };

    MoveForwardAction = MakeAction(TEXT("MoveForward"), EInputActionValueType::Axis1D);
    MoveRightAction = MakeAction(TEXT("MoveRight"), EInputActionValueType::Axis1D);
    LookYawAction = MakeAction(TEXT("LookYaw"), EInputActionValueType::Axis1D);
    LookPitchAction = MakeAction(TEXT("LookPitch"), EInputActionValueType::Axis1D);
    AscendAction = MakeAction(TEXT("Ascend"), EInputActionValueType::Axis1D);
    DescendAction = MakeAction(TEXT("Descend"), EInputActionValueType::Axis1D);
    FlightToggleAction = MakeAction(TEXT("FlightToggle"), EInputActionValueType::Boolean);
    BoostAction = MakeAction(TEXT("Boost"), EInputActionValueType::Boolean);
    JumpAction = MakeAction(TEXT("Jump"), EInputActionValueType::Boolean);

    MapKey(MoveForwardAction, EKeys::W);
    MapKey(MoveForwardAction, EKeys::S, true);
    MapKey(MoveForwardAction, EKeys::Gamepad_LeftY);
    MapKey(MoveRightAction, EKeys::D);
    MapKey(MoveRightAction, EKeys::A, true);
    MapKey(MoveRightAction, EKeys::Gamepad_LeftX);
    MapKey(LookYawAction, EKeys::MouseX);
    MapKey(LookYawAction, EKeys::Gamepad_RightX);
    MapKey(LookPitchAction, EKeys::MouseY, true);
    MapKey(LookPitchAction, EKeys::Gamepad_RightY);
    MapKey(AscendAction, EKeys::E);
    MapKey(AscendAction, EKeys::Gamepad_RightTriggerAxis);
    MapKey(DescendAction, EKeys::Q);
    MapKey(DescendAction, EKeys::Gamepad_LeftTriggerAxis);
    MapKey(FlightToggleAction, EKeys::F);
    MapKey(FlightToggleAction, EKeys::Gamepad_LeftShoulder);
    MapKey(BoostAction, EKeys::LeftShift);
    MapKey(BoostAction, EKeys::Gamepad_RightShoulder);
    MapKey(JumpAction, EKeys::SpaceBar);
    MapKey(JumpAction, EKeys::Gamepad_FaceButton_Bottom);

    if (ULocalPlayer* LocalPlayer = PlayerController->GetLocalPlayer())
    {
        if (UEnhancedInputLocalPlayerSubsystem* Subsystem =
            ULocalPlayer::GetSubsystem<UEnhancedInputLocalPlayerSubsystem>(LocalPlayer))
        {
            Subsystem->AddMappingContext(RuntimeMappingContext, 0);
        }
    }

    EnhancedInput->BindAction(MoveForwardAction, ETriggerEvent::Triggered, this, &AInvincibleCharacter::HandleMoveForward);
    EnhancedInput->BindAction(MoveRightAction, ETriggerEvent::Triggered, this, &AInvincibleCharacter::HandleMoveRight);
    EnhancedInput->BindAction(LookYawAction, ETriggerEvent::Triggered, this, &AInvincibleCharacter::HandleLookYaw);
    EnhancedInput->BindAction(LookPitchAction, ETriggerEvent::Triggered, this, &AInvincibleCharacter::HandleLookPitch);
    EnhancedInput->BindAction(AscendAction, ETriggerEvent::Triggered, this, &AInvincibleCharacter::HandleAscend);
    EnhancedInput->BindAction(DescendAction, ETriggerEvent::Triggered, this, &AInvincibleCharacter::HandleDescend);
    EnhancedInput->BindAction(FlightToggleAction, ETriggerEvent::Started, this, &AInvincibleCharacter::ToggleFlight);
    EnhancedInput->BindAction(BoostAction, ETriggerEvent::Started, this, &AInvincibleCharacter::SetBoost);
    EnhancedInput->BindAction(BoostAction, ETriggerEvent::Completed, this, &AInvincibleCharacter::StopBoost);
    EnhancedInput->BindAction(JumpAction, ETriggerEvent::Started, this, &ACharacter::Jump);
    EnhancedInput->BindAction(JumpAction, ETriggerEvent::Completed, this, &ACharacter::StopJumping);
}

void AInvincibleCharacter::HandleMoveForward(const FInputActionValue& Value)
{
    const float Axis = Value.Get<float>();
    if (Controller && !FMath::IsNearlyZero(Axis))
    {
        const FRotator ControlRotation = Controller->GetControlRotation();
        const FRotator YawRotation(0.0f, ControlRotation.Yaw, 0.0f);
        const FVector Direction = bIsFlying ? FollowCamera->GetForwardVector() : FRotationMatrix(YawRotation).GetUnitAxis(EAxis::X);
        AddMovementInput(Direction, Axis);
    }
}

void AInvincibleCharacter::HandleMoveRight(const FInputActionValue& Value)
{
    const float Axis = Value.Get<float>();
    if (Controller && !FMath::IsNearlyZero(Axis))
    {
        const FRotator ControlRotation = Controller->GetControlRotation();
        const FRotator YawRotation(0.0f, ControlRotation.Yaw, 0.0f);
        const FVector Direction = bIsFlying ? FollowCamera->GetRightVector() : FRotationMatrix(YawRotation).GetUnitAxis(EAxis::Y);
        AddMovementInput(Direction, Axis);
    }
}

void AInvincibleCharacter::HandleLookYaw(const FInputActionValue& Value)
{
    AddControllerYawInput(Value.Get<float>());
}

void AInvincibleCharacter::HandleLookPitch(const FInputActionValue& Value)
{
    AddControllerPitchInput(Value.Get<float>());
}

void AInvincibleCharacter::HandleAscend(const FInputActionValue& Value)
{
    if (bIsFlying)
    {
        AddMovementInput(FVector::UpVector, Value.Get<float>());
    }
}

void AInvincibleCharacter::HandleDescend(const FInputActionValue& Value)
{
    if (bIsFlying)
    {
        AddMovementInput(FVector::DownVector, Value.Get<float>());
    }
}

void AInvincibleCharacter::ToggleFlight(const FInputActionValue& Value)
{
    UCharacterMovementComponent* Movement = GetCharacterMovement();
    if (!Movement)
    {
        return;
    }

    bIsFlying = !bIsFlying;
    bIsBoosting = false;
    if (bIsFlying)
    {
        Movement->SetMovementMode(MOVE_Flying);
        Movement->GravityScale = 0.0f;
        Movement->bOrientRotationToMovement = false;
        Movement->MaxFlySpeed = CruiseMaxSpeed;
    }
    else
    {
        Movement->SetMovementMode(MOVE_Falling);
        Movement->GravityScale = 1.0f;
        Movement->bOrientRotationToMovement = true;
    }
}

void AInvincibleCharacter::SetBoost(const FInputActionValue& Value)
{
    bIsBoosting = bIsFlying;
}

void AInvincibleCharacter::StopBoost(const FInputActionValue& Value)
{
    bIsBoosting = false;
}

AInvincibleGameMode::AInvincibleGameMode()
{
    DefaultPawnClass = AInvincibleCharacter::StaticClass();
}
