-- movies_feed table
CREATE TABLE movies_feed (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT,
  video_url TEXT NOT NULL,
  thumbnail_url TEXT,
  duration INT,
  likes_count INT DEFAULT 0,
  views_count INT DEFAULT 0,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL
);

-- likes table
CREATE TABLE likes (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users NOT NULL,
  movie_id UUID REFERENCES movies_feed(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
  UNIQUE(user_id, movie_id)
);

-- bookmarks table
CREATE TABLE bookmarks (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  user_id UUID REFERENCES auth.users NOT NULL,
  movie_id UUID REFERENCES movies_feed(id) ON DELETE CASCADE NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT timezone('utc'::text, now()) NOT NULL,
  UNIQUE(user_id, movie_id)
);

-- RLS Policies
ALTER TABLE movies_feed ENABLE ROW LEVEL SECURITY;
ALTER TABLE likes ENABLE ROW LEVEL SECURITY;
ALTER TABLE bookmarks ENABLE ROW LEVEL SECURITY;

-- Anyone can read movies
CREATE POLICY "Public profiles are viewable by everyone."
  ON movies_feed FOR SELECT
  USING ( true );

-- Authenticated users can insert/select/delete their own likes
CREATE POLICY "Users can manage their own likes."
  ON likes FOR ALL
  USING ( auth.uid() = user_id );

-- Authenticated users can insert/select/delete their own bookmarks
CREATE POLICY "Users can manage their own bookmarks."
  ON bookmarks FOR ALL
  USING ( auth.uid() = user_id );

-- RPC for atomic views increment
CREATE OR REPLACE FUNCTION increment_views(movie_id UUID)
RETURNS void AS $$
BEGIN
  UPDATE movies_feed
  SET views_count = views_count + 1
  WHERE id = movie_id;
END;
$$ LANGUAGE plpgsql;

-- RPC for toggle like
CREATE OR REPLACE FUNCTION toggle_like(movie_id_param UUID)
RETURNS void AS $$
DECLARE
  like_exists BOOLEAN;
BEGIN
  SELECT EXISTS (
    SELECT 1 FROM likes
    WHERE movie_id = movie_id_param AND user_id = auth.uid()
  ) INTO like_exists;

  IF like_exists THEN
    DELETE FROM likes
    WHERE movie_id = movie_id_param AND user_id = auth.uid();

    UPDATE movies_feed
    SET likes_count = likes_count - 1
    WHERE id = movie_id_param;
  ELSE
    INSERT INTO likes (user_id, movie_id)
    VALUES (auth.uid(), movie_id_param);

    UPDATE movies_feed
    SET likes_count = likes_count + 1
    WHERE id = movie_id_param;
  END IF;
END;
$$ LANGUAGE plpgsql;
