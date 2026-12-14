extern void StartOwnMod(void);

__attribute__((constructor))
static void LoadOwnMod(void) {
    StartOwnMod();
}
