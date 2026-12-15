# Build log: Module 1, GoPiGo robot

Notes from assembling the GoPiGo3 robot, following the official build guide.

## A. Stage 1: chassis and motors
1. Orient the base plate so the side marked **up** faces upward.
2. Bag names decoded:
   - "2 Metal Brackets" = Caster Hardware
   - "Hardware from the large bag" = Motor Hardware
3. Mount the motors in the holes labeled **L** and **R** (not "1").
4. Part sources:
   - Step 13 → Controller Hardware
   - Step 16 → Acrylic Hardware
5. Standoffs: small silver posts → holes "2"; long silver posts → holes "1".
6. Step 20 uses parts from Motor Hardware; continue to motor assembly.

## B. Stage 2: board, wheels, battery
1. Skip the camera.
2. Hardware bag references:
   - Step 5 → Caster Hardware
   - Step 8 spacers → Motor Hardware
   - Step 11 gold posts → Controller Hardware
   - Step 12 mini screws → Controller Hardware
   - Step 15 → Acrylic Hardware
3. Steps 17–19: plug the battery pack directly into the GoPiGo3 board. With the rechargeable
   pack you don't need the 8×AA holder.
4. Mount the battery pack on top for stability and smoother driving.
5. Continue to the tutorial's **Connect** step.

## C. First power-on and quick check
- Turn on the power.
- If the power LED flashes endlessly or the antenna LED never turns green, reflash the SD card
  with the official OS. Make sure the card's lock switch is in the unlocked position first:

  ![SD card lock switch](unlock_sd_card.jpg)
- Open **Dashboard → Drive** and test forward, back and turning briefly.
