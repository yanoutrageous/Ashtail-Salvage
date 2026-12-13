extends RefCounted

# This list is outside the gameplay fingerprint so adding an approved build
# does not itself invalidate saves from the current build.
# These builds use the same Z2 snapshot schema. Keep the regular save integrity
# and state validation while opening checkpoints from known compatible builds.
const HASHES := [
	"aafd0e80c8e7d91fb1d3a2dd3e628eabc3ec28a02292a388a9021e36a346cd2d", # Local build before battle loading and effects optimization
	"b5069e2e968cede48cf88b0f5fccd8125968a2a440320a47ab5d32dd74c29b04", # Previous local runtime; only compatibility list changed
	"30919ecf94b3680a4a116544e4b4a499f4602ab5e937aeb4038258a6a37bcafa", # Local Z2 exploration checkpoint (schema 1)
	"05aa08d5835587eda620ae96076e7ad7fc494f6fc7b98c6d6285accf7650d5bc", # Base game 698beba
	"377e072c167f0875e79401a355187f9add35881dc1427f5b3fba05e093481e51", # Local merge 66fece5
	"0912e4179d706121a3d9a93c0ffa4ff72ba9cf5367876489bbeac67c90b1ccc9", # Voxel polish cd37cc1
	"6dab75d62f73388b7bebe59ad2c88edb9c7078bc6caf2d8de3c3fa595ac6fd15", # UI handoff
	"6e997f32b5f01ef7b5a2d763b383cdf8282174eca42b572b44f77b231dc9366c", # UI integration repair
	"a36740400ce1e113950c77e52e16356901b001cf47aab1e5c69634fb762e0adc", # Local polish preview
	"ee33ae31752e35257774dbd41ed67e8a79ececd19d6abc1ef36a4dea177de768", # Local polish checkpoint verification
	"0efc9ea1d03d5043127a321bf6e19c5d8fbe06d8a4aedc2d47226854ff9ede34", # Scene and combat polish
	"df69a96e0a6f336b709e1c57a16a8b866d2392723e79340e2171bc278f86adb0", # First-combat hitch fix
	"cccf3429daad2f9790292b136b7423e4c09c06091dee8389e6d3b4bd731371e7", # Combat impact and lobby door polish
	"57a9a08ee1e2bc704a73d7a27098c8d79ccb374cd6aa5bc751c3415dca636c01", # Background hit checkpoints
	"776a7d6badc69d0955e88d0c3e1fe8e688458e81bc5ffc5f6d864ebebc21617d", # Boss and weapon playtest
	"5640191c4a108b50663a9445bd93759a02067735d331ea49631e7184c81f5633", # Room occlusion, before removing the boss placeholder
	"4e88fbd0277af3f67440dfb5adfe6ed25d54ecdbf50bfc7cdfe4cf08f04d0775", # Room occlusion, with the placeholder hidden
]
