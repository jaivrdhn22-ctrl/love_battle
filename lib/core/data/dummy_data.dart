import '../../features/profile/models/profile_model.dart';

/// Phase‑1 dummy data (in-memory only).
///
/// Notes:
/// - URLs are remote for quick MVP iteration; UI falls back gracefully if images fail.
/// - Matches are simulated via [kMutualLikeProfileIds].

const List<String> kInterestOptions = <String>[
  'Coffee',
  'Coding',
  'Gym',
  'Music',
  'Dance',
  'Photography',
  'Movies',
  'K‑dramas',
  'Sports',
  'Basketball',
  'Cricket',
  'Travel',
  'Reading',
  'Startups',
  'Fashion',
  'Food',
  'Campus fests',
  'Night walks',
  'Robotics',
  'Guitar',
];

/// Dummy male profiles shown to female users.
const List<AmityProfile> kMaleProfiles = [
  AmityProfile(
    id: '1',
    uid: '1',
    name: 'Arjun Mehta',
    branch: 'B.Tech CSE',
    year: '3rd Year',
    imageUrl: 'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
      'https://images.pexels.com/photos/220453/pexels-photo-220453.jpeg',
      'https://images.pexels.com/photos/2379004/pexels-photo-2379004.jpeg',
    ],
    bio: 'Coding, coffee and late-night campus walks. Looking for good vibes.',
    interests: ['Coding', 'Coffee', 'Night walks'],
    isRecommended: true,
  ),
  AmityProfile(
    id: '2',
    uid: '2',
    name: 'Rahul Verma',
    branch: 'BBA',
    year: '2nd Year',
    imageUrl:
        'https://images.pexels.com/photos/3777948/pexels-photo-3777948.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/3777948/pexels-photo-3777948.jpeg',
      'https://images.pexels.com/photos/2379004/pexels-photo-2379004.jpeg',
    ],
    bio: 'Hoops, hip-hop and hanging out at the food court.',
    interests: ['Basketball', 'Music', 'Food'],
    isRecommended: true,
  ),
  AmityProfile(
    id: '3',
    uid: '3',
    name: 'Kunal Singh',
    branch: 'B.Tech ECE',
    year: '4th Year',
    imageUrl: 'https://images.pexels.com/photos/220453/pexels-photo-220453.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/220453/pexels-photo-220453.jpeg',
      'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
    ],
    bio: 'Techie by day, guitarist by night. Let’s talk music & movies.',
    interests: ['Guitar', 'Movies', 'Tech'],
    isRecommended: true,
  ),
  AmityProfile(
    id: '4',
    uid: '4',
    name: 'Rohan Gupta',
    branch: 'BCA',
    year: '1st Year',
    imageUrl:
        'https://images.pexels.com/photos/2379004/pexels-photo-2379004.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/2379004/pexels-photo-2379004.jpeg',
      'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
    ],
    bio: 'New on campus. Exploring everything, including Amor.',
    interests: ['Photography', 'Campus fests', 'Food'],
  ),
  AmityProfile(
    id: '5',
    uid: '5',
    name: 'Aditya Jain',
    branch: 'B.Com (Hons)',
    year: '3rd Year',
    imageUrl:
        'https://images.pexels.com/photos/3153201/pexels-photo-3153201.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/3153201/pexels-photo-3153201.jpeg',
      'https://images.pexels.com/photos/220453/pexels-photo-220453.jpeg',
    ],
    bio: 'Finance nerd with a soft spot for sunsets at the hostel terrace.',
    interests: ['Reading', 'Travel', 'Coffee'],
  ),
  AmityProfile(
    id: '6',
    uid: '6',
    name: 'Varun Rao',
    branch: 'MBA',
    year: '1st Year',
    imageUrl: 'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/614810/pexels-photo-614810.jpeg',
      'https://images.pexels.com/photos/3153201/pexels-photo-3153201.jpeg',
    ],
    bio: 'Case studies, chai and conversations that last all night.',
    interests: ['Startups', 'Chai', 'Music'],
  ),
];

/// Dummy female profiles shown to male users.
const List<AmityProfile> kFemaleProfiles = [
  AmityProfile(
    id: 'f1',
    uid: 'f1',
    name: 'Aisha Kapoor',
    branch: 'B.Tech CSE',
    year: '2nd Year',
    imageUrl:
        'https://images.pexels.com/photos/415829/pexels-photo-415829.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/415829/pexels-photo-415829.jpeg',
      'https://images.pexels.com/photos/774909/pexels-photo-774909.jpeg',
    ],
    bio: 'Designing apps, doodling in class, vibing to indie playlists.',
    interests: ['Design', 'Music', 'Coding'],
    isRecommended: true,
  ),
  AmityProfile(
    id: 'f2',
    uid: 'f2',
    name: 'Meera Chauhan',
    branch: 'BBA',
    year: '3rd Year',
    imageUrl:
        'https://images.pexels.com/photos/733872/pexels-photo-733872.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/733872/pexels-photo-733872.jpeg',
      'https://images.pexels.com/photos/2381069/pexels-photo-2381069.jpeg',
    ],
    bio: 'Case competitions by day, K-dramas by night.',
    interests: ['K‑dramas', 'Coffee', 'Dance'],
    isRecommended: true,
  ),
  AmityProfile(
    id: 'f3',
    uid: 'f3',
    name: 'Naina Bhatia',
    branch: 'BA Psychology',
    year: '1st Year',
    imageUrl:
        'https://images.pexels.com/photos/774909/pexels-photo-774909.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/774909/pexels-photo-774909.jpeg',
      'https://images.pexels.com/photos/733872/pexels-photo-733872.jpeg',
    ],
    bio: 'People watcher, book lover, always up for campus walks.',
    interests: ['Reading', 'Night walks', 'Photography'],
    isRecommended: true,
  ),
  AmityProfile(
    id: 'f4',
    uid: 'f4',
    name: 'Riya Sharma',
    branch: 'B.Tech ECE',
    year: '4th Year',
    imageUrl:
        'https://images.pexels.com/photos/1130626/pexels-photo-1130626.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/1130626/pexels-photo-1130626.jpeg',
      'https://images.pexels.com/photos/415829/pexels-photo-415829.jpeg',
    ],
    bio: 'Robotics club lead and chai connoisseur.',
    interests: ['Robotics', 'Chai', 'Music'],
  ),
  AmityProfile(
    id: 'f5',
    uid: 'f5',
    name: 'Sanya Malik',
    branch: 'MBA',
    year: '1st Year',
    imageUrl:
        'https://images.pexels.com/photos/2381069/pexels-photo-2381069.jpeg',
    photoUrls: [
      'https://images.pexels.com/photos/2381069/pexels-photo-2381069.jpeg',
      'https://images.pexels.com/photos/733872/pexels-photo-733872.jpeg',
    ],
    bio: 'Brand strategy geek, loves campus fests.',
    interests: ['Fashion', 'Campus fests', 'Dance'],
  ),
];

/// Simulated "they already liked you" pool.
///
/// If you like one of these, it becomes a mutual match instantly (Phase‑1 demo).
const Set<String> kMutualLikeProfileIds = <String>{
  '1',
  '2',
  'f1',
};


